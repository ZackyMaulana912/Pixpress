import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

struct UpscaleResult: Equatable, Sendable {
    let output: URL
    let byteCount: Int64
    let width: Int
    let height: Int
}

enum Upscaler {
    static let maxOutputSide = 16384
    /// High, because the point of upscaling is detail. The file grows anyway.
    static let outputQuality = 0.92

    struct Target: Equatable {
        let type: UTType
        let pathExtension: String
        let isLossy: Bool
        /// JPEG has no transparency, so any transparent pixels become white.
        var flattensAlpha: Bool { type == .jpeg }
    }

    /// With the automatic format, JPEG, HEIC and PNG keep their format and
    /// everything else becomes PNG, which ImageIO can always write and which
    /// keeps transparency. A chosen format applies to every image.
    static func target(forSourceType identifier: String, inputExtension: String, format: OutputFormat = .automatic) -> Target {
        switch format {
        case .automatic:
            break
        case .jpeg:
            let pathExtension = identifier == UTType.jpeg.identifier ? inputExtension : "jpg"
            return Target(type: .jpeg, pathExtension: pathExtension, isLossy: true)
        case .heic:
            let pathExtension = identifier == UTType.heic.identifier ? inputExtension : "heic"
            return Target(type: .heic, pathExtension: pathExtension, isLossy: true)
        }
        return switch identifier {
        case UTType.jpeg.identifier: Target(type: .jpeg, pathExtension: inputExtension, isLossy: true)
        case UTType.heic.identifier: Target(type: .heic, pathExtension: inputExtension, isLossy: true)
        case UTType.png.identifier: Target(type: .png, pathExtension: inputExtension, isLossy: false)
        default: Target(type: .png, pathExtension: "png", isLossy: false)
        }
    }

    static func suffix(for scale: UpscaleScale) -> String {
        OutputNaming.suffix + "-\(scale.rawValue)x"
    }

    /// Synchronous and heavy: call it off the main thread. `progress` goes from 0 to 1 as tiles finish.
    static func upscale(
        _ input: URL,
        scale: UpscaleScale,
        keepsMetadata: Bool,
        format: OutputFormat = .automatic,
        progress: (Double) -> Void = { _ in }
    ) throws -> UpscaleResult {
        let contentType = try? input.resourceValues(forKeys: [.contentTypeKey]).contentType
        guard contentType?.conforms(to: .image) == true else { throw UpscaleError.notAnImage }

        let sourceOptions = [kCGImageSourceShouldCache: false] as CFDictionary
        guard let source = CGImageSourceCreateWithURL(input as CFURL, sourceOptions),
              let typeIdentifier = CGImageSourceGetType(source) as String?
        else { throw CompressionError.unreadable }
        guard CGImageSourceGetCount(source) == 1 else { throw CompressionError.multipleImages }

        let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any] ?? [:]
        guard let pixelWidth = properties[kCGImagePropertyPixelWidth] as? Int,
              let pixelHeight = properties[kCGImagePropertyPixelHeight] as? Int
        else { throw CompressionError.unreadable }
        guard max(pixelWidth, pixelHeight) * scale.rawValue <= maxOutputSide else {
            throw UpscaleError.tooLarge(maxSide: maxOutputSide)
        }

        let image = try decodeUpright(source, longestSide: max(pixelWidth, pixelHeight))
        let colorSpace = image.colorSpace.flatMap { $0.model == .rgb && $0.supportsOutput ? $0 : nil }
            ?? CGColorSpace(name: CGColorSpace.sRGB)!
        guard let prepared = PreparedSource(image: image, colorSpace: colorSpace, minimumSide: ModelLoader.tileSize) else {
            throw CompressionError.unreadable
        }

        let model = try ModelLoader.load()
        let rgb = try TileProcessor.run(model: model, source: prepared, scale: scale.rawValue, progress: progress)
        let target = target(forSourceType: typeIdentifier, inputExtension: input.pathExtension, format: format)
        let withAlpha = try prepared.alpha.map { try applyAlpha($0, to: rgb) } ?? rgb
        guard let result = target.flattensAlpha ? ImageCompressor.flattenedOnWhite(withAlpha) : withAlpha else {
            throw CompressionError.writeFailed
        }

        let temporary = try CompressionOutput.temporaryURL(nextTo: input, pathExtension: target.pathExtension)
        defer { CompressionOutput.discardTemporary(temporary) }
        guard let destination = CGImageDestinationCreateWithURL(
            temporary as CFURL, target.type.identifier as CFString, 1, nil
        ) else { throw CompressionError.writeFailed }

        var options = keepsMetadata ? metadataForUprightImage(properties) : [:]
        if target.isLossy {
            options[kCGImageDestinationLossyCompressionQuality] = outputQuality
        }
        CGImageDestinationAddImage(destination, result, options as CFDictionary)
        guard CGImageDestinationFinalize(destination) else { throw CompressionError.writeFailed }

        let output = try OutputNaming.place(
            temporary, nextTo: input, pathExtension: target.pathExtension, suffix: suffix(for: scale)
        )
        return UpscaleResult(
            output: output,
            byteCount: CompressionOutput.byteCount(of: output) ?? 0,
            width: result.width,
            height: result.height
        )
    }

    /// Decodes at full size with the EXIF rotation already applied to the pixels,
    /// so the model sees the photo the way people do.
    private static func decodeUpright(_ source: CGImageSource, longestSide: Int) throws -> CGImage {
        let options = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: longestSide,
            kCGImageSourceShouldCacheImmediately: true,
        ] as CFDictionary
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options) else {
            throw CompressionError.unreadable
        }
        return image
    }

    private static func applyAlpha(_ alpha: CGImage, to rgb: CGImage) throws -> CGImage {
        let bounds = CGRect(x: 0, y: 0, width: rgb.width, height: rgb.height)
        guard let mask = CGContext(
            data: nil, width: rgb.width, height: rgb.height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue
        ), let space = rgb.colorSpace, let combined = CGContext(
            data: nil, width: rgb.width, height: rgb.height, bitsPerComponent: 8, bytesPerRow: 0,
            space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { throw CompressionError.writeFailed }

        mask.interpolationQuality = .high
        mask.draw(alpha, in: bounds)
        guard let scaledAlpha = mask.makeImage() else { throw CompressionError.writeFailed }
        combined.clip(to: bounds, mask: scaledAlpha)
        combined.draw(rgb, in: bounds)
        guard let image = combined.makeImage() else { throw CompressionError.writeFailed }
        return image
    }

    /// The pixels are already upright and bigger, so orientation and the old
    /// pixel size must not be copied over.
    private static func metadataForUprightImage(_ properties: [CFString: Any]) -> [CFString: Any] {
        let kept: [CFString] = [
            kCGImagePropertyExifDictionary, kCGImagePropertyGPSDictionary, kCGImagePropertyIPTCDictionary,
            kCGImagePropertyTIFFDictionary,
        ]
        var metadata: [CFString: Any] = [:]
        for key in kept {
            guard var dictionary = properties[key] as? [CFString: Any] else { continue }
            dictionary.removeValue(forKey: kCGImagePropertyExifPixelXDimension)
            dictionary.removeValue(forKey: kCGImagePropertyExifPixelYDimension)
            dictionary.removeValue(forKey: kCGImagePropertyTIFFOrientation)
            metadata[key] = dictionary
        }
        metadata[kCGImagePropertyOrientation] = 1
        return metadata
    }
}
