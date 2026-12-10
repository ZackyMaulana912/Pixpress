import CoreGraphics
import Foundation
import ImageIO
import Testing
@testable import Pixpress

struct UpscalerTests {
    private func pixelSize(of url: URL) -> (Int, Int) {
        let properties = TestFiles.properties(of: url)
        return (properties[kCGImagePropertyPixelWidth] as? Int ?? 0, properties[kCGImagePropertyPixelHeight] as? Int ?? 0)
    }

    @Test func doublesAJpegAndKeepsTheFormat() throws {
        let files = try TestFiles()
        defer { files.remove() }
        let input = files.writeImage("foto.jpg", type: "public.jpeg", quality: 0.9, image: TestFiles.makeImage(width: 300, height: 200))
        var reports: [Double] = []

        let result = try Upscaler.upscale(input, scale: .double, keepsMetadata: false) { reports.append($0) }

        #expect(result.output.lastPathComponent == "foto-pixpress-2x.jpg")
        #expect(result.width == 600 && result.height == 400)
        #expect(pixelSize(of: result.output) == (600, 400))
        #expect(reports.last == 1)
        #expect(reports == reports.sorted())
        #expect(files.contents() == ["foto-pixpress-2x.jpg", "foto.jpg"])
    }

    @Test func stopsWhenCancelledAndLeavesNothingBehind() async throws {
        let files = try TestFiles()
        defer { files.remove() }
        let input = files.writeImage("foto.jpg", type: "public.jpeg", quality: 0.9, image: TestFiles.makeImage(width: 1200, height: 800))
        let (started, signal) = AsyncStream<Void>.makeStream()

        let task = Task {
            try Upscaler.upscale(input, scale: .double, keepsMetadata: false) { _ in signal.yield() }
        }
        for await _ in started { break }
        task.cancel()

        await #expect(throws: CancellationError.self) { try await task.value }
        #expect(files.contents() == ["foto.jpg"])
    }

    @Test func quadruplesASmallPngAndKeepsTransparency() throws {
        let files = try TestFiles()
        defer { files.remove() }
        let input = files.writeImage("logo.png", type: "public.png", image: TestFiles.makeImage(width: 100, height: 80, transparentCorner: true))

        let result = try Upscaler.upscale(input, scale: .quadruple, keepsMetadata: false)

        #expect(result.output.lastPathComponent == "logo-pixpress-4x.png")
        #expect(pixelSize(of: result.output) == (400, 320))
        let image = try #require(CGImageSourceCreateWithURL(result.output as CFURL, nil).flatMap { CGImageSourceCreateImageAtIndex($0, 0, nil) })
        #expect(PreparedSource.hasAlpha(image))
        // The source's top left 10x10 corner is clear, so the top left 40x40 of the result should be too.
        #expect(alpha(of: image, x: 5, y: 5) == 0)
        #expect(alpha(of: image, x: 200, y: 200) == 255)
    }

    @Test func appliesRotationToThePixels() throws {
        let files = try TestFiles()
        defer { files.remove() }
        let input = files.writeImage(
            "potret.jpg", type: "public.jpeg", quality: 0.9,
            image: TestFiles.makeImage(width: 300, height: 200), metadata: [kCGImagePropertyOrientation: 6]
        )

        let result = try Upscaler.upscale(input, scale: .double, keepsMetadata: true)

        #expect(pixelSize(of: result.output) == (400, 600))
        let orientation = TestFiles.properties(of: result.output)[kCGImagePropertyOrientation] as? Int
        #expect(orientation == nil || orientation == 1)
    }

    @Test func keepsMetadataOnlyWhenAsked() throws {
        let files = try TestFiles()
        defer { files.remove() }
        let input = files.writeImage(
            "foto.jpg", type: "public.jpeg", quality: 0.9,
            image: TestFiles.makeImage(width: 200, height: 200), metadata: TestFiles.sampleMetadata()
        )

        let stripped = try Upscaler.upscale(input, scale: .double, keepsMetadata: false)
        let kept = try Upscaler.upscale(input, scale: .double, keepsMetadata: true)

        #expect(TestFiles.properties(of: stripped.output)[kCGImagePropertyGPSDictionary] == nil)
        #expect(TestFiles.properties(of: kept.output)[kCGImagePropertyGPSDictionary] != nil)
        #expect(kept.output.lastPathComponent == "foto-pixpress-2x-2.jpg")
    }

    @Test func rejectsPdfAndOtherFiles() throws {
        let files = try TestFiles()
        defer { files.remove() }
        let text = files.url("catatan.txt")
        try Data("bukan gambar".utf8).write(to: text)
        let pdf = files.url("dokumen.pdf")
        try Data("%PDF-1.4\n%%EOF\n".utf8).write(to: pdf)

        #expect(throws: UpscaleError.notAnImage) { try Upscaler.upscale(text, scale: .double, keepsMetadata: false) }
        #expect(throws: UpscaleError.notAnImage) { try Upscaler.upscale(pdf, scale: .double, keepsMetadata: false) }
        #expect(files.contents() == ["catatan.txt", "dokumen.pdf"])
    }

    @Test func rejectsOutputLongerThanTheLimit() throws {
        let files = try TestFiles()
        defer { files.remove() }
        let input = files.writeImage("panorama.png", type: "public.png", image: TestFiles.makeImage(width: 4200, height: 50))

        #expect(throws: UpscaleError.tooLarge(maxSide: 16384)) {
            try Upscaler.upscale(input, scale: .quadruple, keepsMetadata: false)
        }
        #expect(files.contents() == ["panorama.png"])
    }

    @Test func savesInTheChosenFormat() throws {
        let files = try TestFiles()
        defer { files.remove() }
        let photo = files.writeImage("foto.jpg", type: "public.jpeg", quality: 0.9, image: TestFiles.makeImage(width: 300, height: 200))
        let logo = files.writeImage("logo.png", type: "public.png", image: TestFiles.makeImage(width: 100, height: 80, transparentCorner: true))

        let heic = try Upscaler.upscale(photo, scale: .double, keepsMetadata: false, format: .heic)
        #expect(heic.output.lastPathComponent == "foto-pixpress-2x.heic")
        #expect(pixelSize(of: heic.output) == (600, 400))

        let transparentHeic = try Upscaler.upscale(logo, scale: .double, keepsMetadata: false, format: .heic)
        let kept = try #require(CGImageSourceCreateWithURL(transparentHeic.output as CFURL, nil).flatMap { CGImageSourceCreateImageAtIndex($0, 0, nil) })
        #expect(alpha(of: kept, x: 5, y: 5) < 128)

        let jpeg = try Upscaler.upscale(logo, scale: .double, keepsMetadata: false, format: .jpeg)
        #expect(jpeg.output.lastPathComponent == "logo-pixpress-2x.jpg")
        let flattened = try #require(CGImageSourceCreateWithURL(jpeg.output as CFURL, nil).flatMap { CGImageSourceCreateImageAtIndex($0, 0, nil) })
        #expect(ImageCompressor.isOpaque(flattened))
    }

    private func alpha(of image: CGImage, x: Int, y: Int) -> UInt8 {
        let context = CGContext(
            data: nil, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: image.width * 4,
            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        let pixels = context.data!.assumingMemoryBound(to: UInt8.self)
        return pixels[(y * image.width + x) * 4 + 3]
    }
}
