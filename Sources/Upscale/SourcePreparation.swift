import CoreGraphics
import Foundation

/// Turns a decoded image into what the model expects: opaque RGB, at least one
/// tile in each direction. Transparency is split off and upscaled separately.
struct PreparedSource {
    /// Opaque, straight (not premultiplied) colors. Padded on the right and
    /// bottom by repeating the edge pixels when the image is smaller than a tile.
    let bitmap: RGBABitmap
    /// Original size, before padding.
    let width: Int
    let height: Int
    /// Grayscale alpha channel at the original size, or nil for opaque images.
    let alpha: CGImage?

    init?(image: CGImage, colorSpace: CGColorSpace, minimumSide: Int) {
        width = image.width
        height = image.height
        bitmap = RGBABitmap(width: max(width, minimumSide), height: max(height, minimumSide), colorSpace: colorSpace)
        guard let context = bitmap.makeContext() else { return nil }
        // CG puts y = 0 at the bottom, so this keeps the image in the top left rows of memory.
        context.draw(image, in: CGRect(x: 0, y: bitmap.height - height, width: width, height: height))

        alpha = Self.hasAlpha(image) ? Self.splitAlpha(bitmap, width: width, height: height) : nil
        Self.padEdges(bitmap, width: width, height: height)
    }

    static func hasAlpha(_ image: CGImage) -> Bool {
        switch image.alphaInfo {
        case .none, .noneSkipFirst, .noneSkipLast: false
        default: true
        }
    }

    /// Copies alpha out, un-premultiplies the colors and makes every pixel opaque.
    /// Without un-premultiplying, soft edges would come out dark.
    private static func splitAlpha(_ bitmap: RGBABitmap, width: Int, height: Int) -> CGImage? {
        var alpha = [UInt8](repeating: 0, count: width * height)
        for y in 0..<height {
            let row = bitmap.pixels + y * bitmap.bytesPerRow
            for x in 0..<width {
                let pixel = row + x * 4
                let a = pixel[3]
                alpha[y * width + x] = a
                if a > 0 && a < 255 {
                    for channel in 0..<3 {
                        pixel[channel] = UInt8(min(255, (Int(pixel[channel]) * 255 + Int(a) / 2) / Int(a)))
                    }
                }
                pixel[3] = 255
            }
        }
        guard let provider = CGDataProvider(data: Data(alpha) as CFData) else { return nil }
        return CGImage(
            width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 8, bytesPerRow: width,
            space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.none.rawValue),
            provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent
        )
    }

    private static func padEdges(_ bitmap: RGBABitmap, width: Int, height: Int) {
        if bitmap.width > width {
            for y in 0..<height {
                let row = bitmap.pixels + y * bitmap.bytesPerRow
                let edge = row + (width - 1) * 4
                for x in width..<bitmap.width {
                    (row + x * 4).update(from: edge, count: 4)
                }
            }
        }
        let lastRow = bitmap.pixels + (height - 1) * bitmap.bytesPerRow
        for y in height..<bitmap.height {
            (bitmap.pixels + y * bitmap.bytesPerRow).update(from: lastRow, count: bitmap.bytesPerRow)
        }
    }
}
