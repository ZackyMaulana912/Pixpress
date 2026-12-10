import CoreGraphics
import CoreML
import CoreVideo
import Foundation

/// Runs the model tile by tile, so memory stays flat no matter how big the image is.
enum TileProcessor {
    static let overlap = 16

    /// Returns opaque RGB at `scale` times the source size. `scale` may be smaller
    /// than the model's own scale; tiles are then resampled as they are placed.
    static func run(
        model: MLModel,
        source: PreparedSource,
        scale: Int,
        progress: (Double) -> Void
    ) throws -> CGImage {
        let tile = ModelLoader.tileSize
        let outputWidth = source.width * scale
        let outputHeight = source.height * scale
        guard let output = CGContext(
            data: nil, width: outputWidth, height: outputHeight, bitsPerComponent: 8, bytesPerRow: 0,
            space: source.bitmap.colorSpace, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        ) else { throw CompressionError.writeFailed }
        output.interpolationQuality = scale == ModelLoader.modelScale ? .none : .high

        let columns = TileLayout.spans(length: source.bitmap.width, size: tile, overlap: overlap)
        let rows = TileLayout.spans(length: source.bitmap.height, size: tile, overlap: overlap)
        let input = try makePixelBuffer(size: tile)
        let total = Double(columns.count * rows.count)
        var done = 0.0

        for row in rows {
            for column in columns {
                // Checked between tiles, so a cancelled upscale stops within one tile.
                try Task.checkCancellation()
                try autoreleasepool {
                    copy(source.bitmap, x: column.start, y: row.start, into: input)
                    let result = try predict(model, input: input, colorSpace: source.bitmap.colorSpace)

                    // Rects in output pixels, flipped because CG puts y = 0 at the bottom.
                    let tileRect = CGRect(
                        x: column.start * scale, y: outputHeight - (row.start + tile) * scale,
                        width: tile * scale, height: tile * scale
                    )
                    let coreRect = CGRect(
                        x: column.core.lowerBound * scale, y: outputHeight - row.core.upperBound * scale,
                        width: column.core.count * scale, height: row.core.count * scale
                    )
                    output.saveGState()
                    output.clip(to: coreRect)
                    output.draw(result, in: tileRect)
                    output.restoreGState()
                }
                done += 1
                progress(done / total)
            }
        }
        guard let image = output.makeImage() else { throw CompressionError.writeFailed }
        return image
    }

    private static func makePixelBuffer(size: Int) throws -> CVPixelBuffer {
        var buffer: CVPixelBuffer?
        let attributes = [kCVPixelBufferIOSurfacePropertiesKey: [:]] as CFDictionary
        let status = CVPixelBufferCreate(nil, size, size, kCVPixelFormatType_32BGRA, attributes, &buffer)
        guard status == kCVReturnSuccess, let buffer else { throw UpscaleError.modelUnavailable }
        return buffer
    }

    /// Copies one tile from RGBA memory into a BGRA pixel buffer, without any color conversion.
    private static func copy(_ bitmap: RGBABitmap, x: Int, y: Int, into buffer: CVPixelBuffer) {
        CVPixelBufferLockBaseAddress(buffer, [])
        defer { CVPixelBufferUnlockBaseAddress(buffer, []) }
        guard let base = CVPixelBufferGetBaseAddress(buffer)?.assumingMemoryBound(to: UInt8.self) else { return }
        let size = CVPixelBufferGetWidth(buffer)
        let bufferRowBytes = CVPixelBufferGetBytesPerRow(buffer)
        for row in 0..<size {
            let from = bitmap.pixels + (y + row) * bitmap.bytesPerRow + x * 4
            let to = base + row * bufferRowBytes
            for column in 0..<size {
                let source = from + column * 4
                let target = to + column * 4
                target[0] = source[2]
                target[1] = source[1]
                target[2] = source[0]
                target[3] = 255
            }
        }
    }

    private static func predict(_ model: MLModel, input: CVPixelBuffer, colorSpace: CGColorSpace) throws -> CGImage {
        let features = try MLDictionaryFeatureProvider(dictionary: ["input": MLFeatureValue(pixelBuffer: input)])
        guard let buffer = try model.prediction(from: features).featureValue(for: "output")?.imageBufferValue else {
            throw UpscaleError.modelUnavailable
        }
        CVPixelBufferLockBaseAddress(buffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(buffer, .readOnly) }

        let byteOrder: CGBitmapInfo
        switch CVPixelBufferGetPixelFormatType(buffer) {
        case kCVPixelFormatType_32BGRA: byteOrder = .byteOrder32Little
        case kCVPixelFormatType_32ARGB: byteOrder = .byteOrder32Big
        default: throw UpscaleError.modelUnavailable
        }
        guard let context = CGContext(
            data: CVPixelBufferGetBaseAddress(buffer),
            width: CVPixelBufferGetWidth(buffer), height: CVPixelBufferGetHeight(buffer),
            bitsPerComponent: 8, bytesPerRow: CVPixelBufferGetBytesPerRow(buffer), space: colorSpace,
            bitmapInfo: byteOrder.rawValue | CGImageAlphaInfo.noneSkipFirst.rawValue
        ), let image = context.makeImage() else { throw UpscaleError.modelUnavailable }
        return image
    }
}
