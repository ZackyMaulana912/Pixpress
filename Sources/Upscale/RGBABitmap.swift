import CoreGraphics
import Foundation

/// 8-bit RGBA pixels owned in memory, top row first.
final class RGBABitmap {
    let width: Int
    let height: Int
    let bytesPerRow: Int
    let colorSpace: CGColorSpace
    let pixels: UnsafeMutablePointer<UInt8>

    init(width: Int, height: Int, colorSpace: CGColorSpace) {
        self.width = width
        self.height = height
        self.bytesPerRow = width * 4
        self.colorSpace = colorSpace
        pixels = .allocate(capacity: bytesPerRow * height)
        pixels.initialize(repeating: 0, count: bytesPerRow * height)
    }

    deinit {
        pixels.deallocate()
    }

    func makeContext() -> CGContext? {
        CGContext(
            data: pixels, width: width, height: height, bitsPerComponent: 8, bytesPerRow: bytesPerRow,
            space: colorSpace, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )
    }
}
