import Foundation
import ImageIO
import UniformTypeIdentifiers

enum ImageCompressor {
    struct Target: Equatable {
        let type: UTType
        let pathExtension: String
        let isLossy: Bool
    }

    static func target(forSourceType identifier: String, inputExtension: String) -> Target? {
        switch identifier {
        case UTType.jpeg.identifier:
            Target(type: .jpeg, pathExtension: inputExtension, isLossy: true)
        case UTType.heic.identifier:
            Target(type: .heic, pathExtension: inputExtension, isLossy: true)
        case UTType.png.identifier:
            Target(type: .png, pathExtension: inputExtension, isLossy: false)
        default:
            nil
        }
    }

    /// Synchronous and CPU heavy: call it off the main thread.
    static func compress(_ input: URL, preset: CompressionPreset) throws -> CompressionResult {
        let sourceOptions = [kCGImageSourceShouldCache: false] as CFDictionary
        guard let source = CGImageSourceCreateWithURL(input as CFURL, sourceOptions) else {
            throw CompressionError.unreadable
        }
        guard let typeIdentifier = CGImageSourceGetType(source) as String?,
              let target = target(forSourceType: typeIdentifier, inputExtension: input.pathExtension) else {
            throw CompressionError.unsupportedType
        }
        guard CGImageSourceGetCount(source) == 1 else { throw CompressionError.multipleImages }
        guard let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
            throw CompressionError.unreadable
        }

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
        let metadata = CGImageSourceCopyMetadataAtIndex(source, 0, nil)
        CGImageDestinationAddImageAndMetadata(destination, image, metadata, options as CFDictionary)
        guard CGImageDestinationFinalize(destination) else { throw CompressionError.writeFailed }

        return try CompressionOutput.finish(temporary: temporary, input: input, pathExtension: target.pathExtension)
    }
}
