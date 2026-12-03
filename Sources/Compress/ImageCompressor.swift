import Foundation
import ImageIO
import UniformTypeIdentifiers

enum ImageCompressor {
    struct Target: Equatable {
        let type: UTType
        let pathExtension: String
        let isLossy: Bool
        /// JPEG has no transparency, so transparent pixels become white.
        var flattensAlpha = false
    }

    static func target(forSourceType identifier: String, inputExtension: String) -> Target? {
        switch identifier {
        case UTType.jpeg.identifier:
            Target(type: .jpeg, pathExtension: inputExtension, isLossy: true)
        case UTType.heic.identifier:
            Target(type: .heic, pathExtension: inputExtension, isLossy: true)
        case UTType.png.identifier:
            Target(type: .png, pathExtension: inputExtension, isLossy: false)
        case UTType.webP.identifier:
            // ImageIO can read WebP but cannot write it.
            Target(type: .jpeg, pathExtension: "jpg", isLossy: true, flattensAlpha: true)
        default:
            nil
        }
    }

    /// Synchronous and CPU heavy: call it off the main thread.
    /// When `keepsMetadata` is false, EXIF, GPS, IPTC and XMP are dropped.
    /// Orientation is always kept, otherwise rotated photos would display sideways.
    static func compress(_ input: URL, preset: CompressionPreset, keepsMetadata: Bool) throws -> CompressionResult {
        let sourceOptions = [kCGImageSourceShouldCache: false] as CFDictionary
        guard let source = CGImageSourceCreateWithURL(input as CFURL, sourceOptions) else {
            throw CompressionError.unreadable
        }
        guard let typeIdentifier = CGImageSourceGetType(source) as String?,
              let target = target(forSourceType: typeIdentifier, inputExtension: input.pathExtension) else {
            throw CompressionError.unsupportedType
        }
        guard CGImageSourceGetCount(source) == 1 else { throw CompressionError.multipleImages }
        guard let decoded = CGImageSourceCreateImageAtIndex(source, 0, nil),
              let image = target.flattensAlpha ? flattenedOnWhite(decoded) : decoded
        else { throw CompressionError.unreadable }

        let temporary = try CompressionOutput.temporaryURL(nextTo: input, pathExtension: target.pathExtension)
        defer { CompressionOutput.discardTemporary(temporary) }

        guard let destination = CGImageDestinationCreateWithURL(
            temporary as CFURL, target.type.identifier as CFString, 1, nil
        ) else { throw CompressionError.writeFailed }

        // HEIC stores rotation outside the metadata block, so it has to be passed explicitly.
        let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
        var options: [CFString: Any] = [:]
        if let orientation = properties?[kCGImagePropertyOrientation] {
            options[kCGImagePropertyOrientation] = orientation
        }
        if target.isLossy {
            options[kCGImageDestinationLossyCompressionQuality] = preset.imageQuality
        }
        if keepsMetadata {
            let metadata = CGImageSourceCopyMetadataAtIndex(source, 0, nil)
            CGImageDestinationAddImageAndMetadata(destination, image, metadata, options as CFDictionary)
        } else {
            CGImageDestinationAddImage(destination, image, options as CFDictionary)
        }
        guard CGImageDestinationFinalize(destination) else { throw CompressionError.writeFailed }

        return try CompressionOutput.finish(temporary: temporary, input: input, pathExtension: target.pathExtension)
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
