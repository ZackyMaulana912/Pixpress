import CoreGraphics
import Foundation
import ImageIO

/// Creates throwaway files for tests in a fresh temporary folder.
struct TestFiles {
    let directory: URL

    init() throws {
        directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("PixpressTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    func remove() {
        try? FileManager.default.removeItem(at: directory)
    }

    func url(_ name: String) -> URL {
        directory.appendingPathComponent(name)
    }

    func contents() -> [String] {
        ((try? FileManager.default.contentsOfDirectory(atPath: directory.path)) ?? []).sorted()
    }

    /// A noisy image, so lossy encoders have real detail to remove.
    static func makeImage(width: Int = 1600, height: Int = 1200, transparentCorner: Bool = false) -> CGImage {
        let alpha = transparentCorner ? CGImageAlphaInfo.premultipliedLast : .noneSkipLast
        let context = CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: alpha.rawValue
        )!
        var generator = SystemRandomNumberGenerator()
        for _ in 0..<20000 {
            context.setFillColor(
                red: .random(in: 0...1, using: &generator), green: .random(in: 0...1, using: &generator),
                blue: .random(in: 0...1, using: &generator), alpha: 1
            )
            context.fill(CGRect(
                x: .random(in: 0..<Double(width), using: &generator),
                y: .random(in: 0..<Double(height), using: &generator),
                width: 6, height: 6
            ))
        }
        if transparentCorner {
            context.clear(CGRect(x: 0, y: height - 10, width: 10, height: 10))
        }
        return context.makeImage()!
    }

    static func sampleMetadata() -> [CFString: Any] { [
        kCGImagePropertyExifDictionary: [kCGImagePropertyExifLensModel: "TestLens"],
        kCGImagePropertyTIFFDictionary: [kCGImagePropertyTIFFMake: "TestCam"],
        kCGImagePropertyGPSDictionary: [
            kCGImagePropertyGPSLatitude: 6.2, kCGImagePropertyGPSLatitudeRef: "S",
            kCGImagePropertyGPSLongitude: 106.8, kCGImagePropertyGPSLongitudeRef: "E",
        ],
        kCGImagePropertyOrientation: 6,
    ] }

    @discardableResult
    func writeImage(
        _ name: String,
        type: String,
        quality: Double? = nil,
        image: CGImage = TestFiles.makeImage(),
        metadata: [CFString: Any] = [:],
        frames: Int = 1
    ) -> URL {
        let url = url(name)
        let destination = CGImageDestinationCreateWithURL(url as CFURL, type as CFString, frames, nil)!
        var properties = metadata
        if let quality { properties[kCGImageDestinationLossyCompressionQuality] = quality }
        for _ in 0..<frames {
            CGImageDestinationAddImage(destination, image, properties as CFDictionary)
        }
        precondition(CGImageDestinationFinalize(destination))
        return url
    }

    static func properties(of url: URL) -> [CFString: Any] {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return [:] }
        return CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any] ?? [:]
    }

    static func byteCount(of url: URL) -> Int64 {
        Int64((try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0)
    }
}
