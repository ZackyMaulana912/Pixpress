import Foundation
import ImageIO
import UniformTypeIdentifiers

enum ImageCompressor {
    enum Encoding: Equatable {
        /// Same lossy format: search for the quality that reaches the preset's target.
        case searchQuality
        /// Format changes to JPEG: one encode at the preset's conversion quality.
        case convert
        /// PNG with transparency stays PNG and is written losslessly.
        case lossless
    }

    struct Target: Equatable {
        let type: UTType
        let pathExtension: String
        let encoding: Encoding
        /// JPEG has no transparency, so any transparent pixels become white.
        /// HEIC and PNG keep them.
        var flattensAlpha: Bool { type == .jpeg }
    }

    /// Steps tried between the top and bottom of a preset's quality range.
    static let qualitySteps = 12

    /// Formats ImageIO can read that Pixpress accepts.
    private static let readableTypes: Set<String> = [
        UTType.jpeg.identifier, UTType.heic.identifier, UTType.png.identifier, UTType.webP.identifier,
    ]

    static func target(
        forSourceType identifier: String, inputExtension: String, isOpaque: Bool, format: OutputFormat = .automatic
    ) -> Target? {
        switch format {
        case .automatic:
            automaticTarget(forSourceType: identifier, inputExtension: inputExtension, isOpaque: isOpaque)
        case .jpeg:
            target(converting: identifier, to: .jpeg, inputExtension: inputExtension, newExtension: "jpg")
        case .heic:
            target(converting: identifier, to: .heic, inputExtension: inputExtension, newExtension: "heic")
        }
    }

    private static func automaticTarget(forSourceType identifier: String, inputExtension: String, isOpaque: Bool) -> Target? {
        switch identifier {
        case UTType.jpeg.identifier:
            Target(type: .jpeg, pathExtension: inputExtension, encoding: .searchQuality)
        case UTType.heic.identifier:
            Target(type: .heic, pathExtension: inputExtension, encoding: .searchQuality)
        case UTType.png.identifier where isOpaque:
            Target(type: .jpeg, pathExtension: "jpg", encoding: .convert)
        case UTType.png.identifier:
            Target(type: .png, pathExtension: inputExtension, encoding: .lossless)
        case UTType.webP.identifier:
            // ImageIO can read WebP but cannot write it.
            Target(type: .jpeg, pathExtension: "jpg", encoding: .convert)
        default:
            nil
        }
    }

    /// A format the user picked. Between JPEG and HEIC the search still aims for
    /// the preset's size; PNG and WebP shrink far more from the change alone.
    private static func target(
        converting identifier: String, to type: UTType, inputExtension: String, newExtension: String
    ) -> Target? {
        guard readableTypes.contains(identifier) else { return nil }
        if identifier == type.identifier {
            return Target(type: type, pathExtension: inputExtension, encoding: .searchQuality)
        }
        let isLossy = identifier == UTType.jpeg.identifier || identifier == UTType.heic.identifier
        return Target(type: type, pathExtension: newExtension, encoding: isLossy ? .searchQuality : .convert)
    }

    /// Synchronous and CPU heavy: call it off the main thread.
    /// When `keepsMetadata` is false, EXIF, GPS, IPTC and XMP are dropped.
    /// Orientation is always kept, otherwise rotated photos would display sideways.
    static func compress(
        _ input: URL, preset: CompressionPreset, keepsMetadata: Bool, format: OutputFormat = .automatic
    ) throws -> CompressionResult {
        let sourceOptions = [kCGImageSourceShouldCache: false] as CFDictionary
        guard let source = CGImageSourceCreateWithURL(input as CFURL, sourceOptions) else {
            throw CompressionError.unreadable
        }
        guard let typeIdentifier = CGImageSourceGetType(source) as String?,
              UTType(typeIdentifier).map({ $0.conforms(to: .image) }) == true
        else { throw CompressionError.unsupportedType }
        guard CGImageSourceGetCount(source) == 1 else { throw CompressionError.multipleImages }
        guard let decoded = CGImageSourceCreateImageAtIndex(source, 0, nil) else { throw CompressionError.unreadable }
        // Scanning every pixel is only worth it when the answer changes the format.
        let checksOpacity = format == .automatic && typeIdentifier == UTType.png.identifier
        guard let target = target(
            forSourceType: typeIdentifier,
            inputExtension: input.pathExtension,
            isOpaque: checksOpacity && isOpaque(decoded),
            format: format
        ) else { throw CompressionError.unsupportedType }
        guard let image = target.flattensAlpha ? flattenedOnWhite(decoded) : decoded else {
            throw CompressionError.unreadable
        }

        // HEIC stores rotation outside the metadata block, so it has to be passed explicitly.
        let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
        var options: [CFString: Any] = [:]
        if let orientation = properties?[kCGImagePropertyOrientation] {
            options[kCGImagePropertyOrientation] = orientation
        }
        let metadata = keepsMetadata ? CGImageSourceCopyMetadataAtIndex(source, 0, nil) : nil
        let encode = { (quality: Double?) throws -> (output: Data, byteCount: Int64) in
            var encodeOptions = options
            if let quality { encodeOptions[kCGImageDestinationLossyCompressionQuality] = quality }
            let data = try encoded(image, as: target.type, metadata: metadata, options: encodeOptions)
            return (data, Int64(data.count))
        }

        let data: Data
        switch target.encoding {
        case .searchQuality:
            let originalSize = CompressionOutput.byteCount(of: input) ?? 0
            let targetBytes = Int64(Double(originalSize) * (1 - preset.targetReduction))
            let qualities = TargetSearch.qualities(in: preset.qualityRange, count: qualitySteps)
            data = try TargetSearch.first(qualities, atMost: targetBytes) { try encode($0) }
        case .convert:
            data = try encode(preset.conversionQuality).output
        case .lossless:
            data = try encode(nil).output
        }

        let temporary = try CompressionOutput.temporaryURL(nextTo: input, pathExtension: target.pathExtension)
        defer { CompressionOutput.discardTemporary(temporary) }
        do {
            try data.write(to: temporary)
        } catch {
            throw CompressionError.writeFailed
        }
        return try CompressionOutput.finish(temporary: temporary, input: input, pathExtension: target.pathExtension)
    }

    private static func encoded(
        _ image: CGImage, as type: UTType, metadata: CGImageMetadata?, options: [CFString: Any]
    ) throws -> Data {
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(data as CFMutableData, type.identifier as CFString, 1, nil) else {
            throw CompressionError.writeFailed
        }
        if let metadata {
            CGImageDestinationAddImageAndMetadata(destination, image, metadata, options as CFDictionary)
        } else {
            CGImageDestinationAddImage(destination, image, options as CFDictionary)
        }
        guard CGImageDestinationFinalize(destination) else { throw CompressionError.writeFailed }
        return data as Data
    }

    /// True when every pixel is fully opaque. Screenshots often carry an alpha
    /// channel that is never used, and those can safely become JPEG.
    static func isOpaque(_ image: CGImage) -> Bool {
        switch image.alphaInfo {
        case .none, .noneSkipFirst, .noneSkipLast:
            return true
        default:
            break
        }
        guard let context = CGContext(
            data: nil, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: image.width * 4,
            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ), let pixels = context.data?.assumingMemoryBound(to: UInt8.self) else { return false }
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        let count = image.width * image.height
        for index in 0..<count where pixels[index * 4 + 3] != 255 {
            return false
        }
        return true
    }

    static func flattenedOnWhite(_ image: CGImage) -> CGImage? {
        switch image.alphaInfo {
        case .none, .noneSkipFirst, .noneSkipLast:
            return image
        default:
            break
        }
        let colorSpace = image.colorSpace.flatMap { $0.model == .rgb ? $0 : nil }
            ?? CGColorSpace(name: CGColorSpace.sRGB)!
        guard let context = CGContext(
            data: nil,
            width: image.width,
            height: image.height,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        ) else { return nil }
        let bounds = CGRect(x: 0, y: 0, width: image.width, height: image.height)
        context.setFillColor(CGColor(gray: 1, alpha: 1))
        context.fill(bounds)
        context.draw(image, in: bounds)
        return context.makeImage()
    }
}
