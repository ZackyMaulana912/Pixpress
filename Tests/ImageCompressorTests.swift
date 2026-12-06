import CoreGraphics
import Foundation
import ImageIO
import Testing
@testable import Pixpress

struct ImageCompressorTests {
    @Test func jpegIsSmallerAndMetadataIsStrippedButOrientationKept() throws {
        let files = try TestFiles()
        defer { files.remove() }
        let input = files.writeImage("photo.jpg", type: "public.jpeg", quality: 0.98, metadata: TestFiles.sampleMetadata())

        let result = try ImageCompressor.compress(input, preset: .balanced, keepsMetadata: false)

        guard case .compressed(let output, let byteCount) = result else {
            Issue.record("expected a compressed result, got \(result)")
            return
        }
        #expect(output.lastPathComponent == "photo-pixpress.jpg")
        #expect(byteCount < TestFiles.byteCount(of: input))
        let properties = TestFiles.properties(of: output)
        #expect(properties[kCGImagePropertyGPSDictionary] == nil)
        #expect((properties[kCGImagePropertyTIFFDictionary] as? [CFString: Any])?[kCGImagePropertyTIFFMake] == nil)
        #expect((properties[kCGImagePropertyExifDictionary] as? [CFString: Any])?[kCGImagePropertyExifLensModel] == nil)
        #expect(properties[kCGImagePropertyOrientation] as? Int == 6)
    }

    @Test func metadataIsKeptWhenAsked() throws {
        let files = try TestFiles()
        defer { files.remove() }
        let input = files.writeImage("photo.jpg", type: "public.jpeg", quality: 0.98, metadata: TestFiles.sampleMetadata())

        guard case .compressed(let output, _) = try ImageCompressor.compress(input, preset: .balanced, keepsMetadata: true) else {
            Issue.record("expected a compressed result")
            return
        }
        let properties = TestFiles.properties(of: output)
        #expect(properties[kCGImagePropertyGPSDictionary] != nil)
        #expect(properties[kCGImagePropertyOrientation] as? Int == 6)
    }

    @Test func heicKeepsOrientation() throws {
        let files = try TestFiles()
        defer { files.remove() }
        let input = files.writeImage("photo.heic", type: "public.heic", quality: 0.98, metadata: TestFiles.sampleMetadata())

        guard case .compressed(let output, _) = try ImageCompressor.compress(input, preset: .maximum, keepsMetadata: false) else {
            Issue.record("expected a compressed result")
            return
        }
        #expect(TestFiles.properties(of: output)[kCGImagePropertyOrientation] as? Int == 6)
    }

    @Test(arguments: CompressionPreset.allCases)
    func originalIsNeverChanged(preset: CompressionPreset) throws {
        let files = try TestFiles()
        defer { files.remove() }
        let input = files.writeImage("photo.jpg", type: "public.jpeg", quality: 0.98)
        let before = try Data(contentsOf: input)

        _ = try ImageCompressor.compress(input, preset: preset, keepsMetadata: false)

        #expect(try Data(contentsOf: input) == before)
    }

    @Test func strongerPresetsGiveSmallerFiles() throws {
        let files = try TestFiles()
        defer { files.remove() }
        let input = files.writeImage("photo.jpg", type: "public.jpeg", quality: 0.98)
        var sizes: [Int64] = []
        for preset in CompressionPreset.allCases {
            guard case .compressed(_, let byteCount) = try ImageCompressor.compress(input, preset: preset, keepsMetadata: false) else {
                Issue.record("expected a compressed result for \(preset)")
                return
            }
            sizes.append(byteCount)
        }
        #expect(sizes[0] > sizes[1] && sizes[1] > sizes[2])
    }

    @Test func alreadySmallFileIsReportedOptimalAndLeavesNoOutput() throws {
        let files = try TestFiles()
        defer { files.remove() }
        let input = files.writeImage("tiny.jpg", type: "public.jpeg", quality: 0.1)

        #expect(try ImageCompressor.compress(input, preset: .light, keepsMetadata: false) == .alreadyOptimal)
        #expect(files.contents() == ["tiny.jpg"])
    }

    @Test func nonImageIsRejected() throws {
        let files = try TestFiles()
        defer { files.remove() }
        let input = files.url("catatan.txt")
        try Data("bukan gambar".utf8).write(to: input)

        #expect(throws: CompressionError.unsupportedType) {
            try ImageCompressor.compress(input, preset: .balanced, keepsMetadata: false)
        }
    }

    @Test func animatedImageIsRejected() throws {
        let files = try TestFiles()
        defer { files.remove() }
        let input = files.writeImage("anim.png", type: "public.png", image: TestFiles.makeImage(width: 64, height: 64), frames: 2)

        #expect(throws: CompressionError.multipleImages) {
            try ImageCompressor.compress(input, preset: .balanced, keepsMetadata: false)
        }
    }

    @Test func webpBecomesJpeg() {
        let target = ImageCompressor.target(forSourceType: "org.webmproject.webp", inputExtension: "webp", isOpaque: false)
        #expect(target?.type == .jpeg)
        #expect(target?.pathExtension == "jpg")
        #expect(target?.flattensAlpha == true)
    }

    @Test func transparentPixelsBecomeWhite() throws {
        let image = TestFiles.makeImage(width: 40, height: 40, transparentCorner: true)
        let flattened = try #require(ImageCompressor.flattenedOnWhite(image))

        let context = CGContext(
            data: nil, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        // The transparent corner is the top-left 10x10 block of the image.
        context.draw(flattened, in: CGRect(x: -2, y: -37, width: 40, height: 40))
        let pixel = context.data!.assumingMemoryBound(to: UInt8.self)
        #expect([pixel[0], pixel[1], pixel[2], pixel[3]] == [255, 255, 255, 255])
    }

    @Test func presetsReachTheirTargetOnAHighQualityPhoto() throws {
        let files = try TestFiles()
        defer { files.remove() }
        let input = files.writeImage("photo.jpg", type: "public.jpeg", quality: 0.98, image: TestFiles.makeImage(width: 2400, height: 1600))
        let original = Double(TestFiles.byteCount(of: input))
        var reductions: [Double] = []
        for preset in CompressionPreset.allCases {
            guard case .compressed(_, let byteCount) = try ImageCompressor.compress(input, preset: preset, keepsMetadata: false) else {
                Issue.record("expected a compressed result for \(preset)")
                return
            }
            let reduction = 1 - Double(byteCount) / original
            reductions.append(reduction)
            #expect(reduction >= preset.targetReduction, "\(preset) only saved \(reduction)")
        }
        #expect(reductions[0] < reductions[1] && reductions[1] < reductions[2])
    }

    @Test func opaquePngBecomesJpeg() throws {
        let files = try TestFiles()
        defer { files.remove() }
        // Screenshots carry an alpha channel even when every pixel is opaque.
        let input = files.writeImage("layar.png", type: "public.png", image: TestFiles.makeImage(width: 800, height: 600, transparentCorner: false, withAlphaChannel: true))

        guard case .compressed(let output, let byteCount) = try ImageCompressor.compress(input, preset: .light, keepsMetadata: false) else {
            Issue.record("expected a compressed result")
            return
        }
        #expect(output.lastPathComponent == "layar-pixpress.jpg")
        #expect(byteCount < TestFiles.byteCount(of: input) / 2)
    }

    @Test func transparentPngStaysPng() throws {
        let image = TestFiles.makeImage(width: 64, height: 64, transparentCorner: true)
        #expect(!ImageCompressor.isOpaque(image))
        let target = ImageCompressor.target(forSourceType: "public.png", inputExtension: "png", isOpaque: false)
        #expect(target?.type == .png)
        #expect(target?.encoding == .lossless)
        #expect(ImageCompressor.target(forSourceType: "public.png", inputExtension: "png", isOpaque: true)?.type == .jpeg)
    }

    @Test func choosingJpegConvertsEveryImageType() {
        let heic = ImageCompressor.target(forSourceType: "public.heic", inputExtension: "HEIC", isOpaque: true, format: .jpeg)
        #expect(heic == ImageCompressor.Target(type: .jpeg, pathExtension: "jpg", encoding: .searchQuality))
        let png = ImageCompressor.target(forSourceType: "public.png", inputExtension: "png", isOpaque: false, format: .jpeg)
        #expect(png == ImageCompressor.Target(type: .jpeg, pathExtension: "jpg", encoding: .convert))
        #expect(png?.flattensAlpha == true)
        let jpeg = ImageCompressor.target(forSourceType: "public.jpeg", inputExtension: "jpeg", isOpaque: true, format: .jpeg)
        #expect(jpeg?.pathExtension == "jpeg")
        #expect(ImageCompressor.target(forSourceType: "com.compuserve.gif", inputExtension: "gif", isOpaque: true, format: .jpeg) == nil)
    }

    @Test func heicBecomesASmallerJpegWhenChosen() throws {
        let files = try TestFiles()
        defer { files.remove() }
        let input = files.writeImage("foto.heic", type: "public.heic", quality: 0.98, metadata: TestFiles.sampleMetadata())

        guard case .compressed(let output, let byteCount) = try ImageCompressor.compress(input, preset: .balanced, keepsMetadata: false, format: .jpeg) else {
            Issue.record("expected a compressed result")
            return
        }
        #expect(output.lastPathComponent == "foto-pixpress.jpg")
        #expect(byteCount < TestFiles.byteCount(of: input))
        #expect(TestFiles.properties(of: output)[kCGImagePropertyOrientation] as? Int == 6)
    }

    @Test func transparentPngBecomesHeicAndStaysTransparent() throws {
        let files = try TestFiles()
        defer { files.remove() }
        let input = files.writeImage("logo.png", type: "public.png", image: TestFiles.makeImage(width: 400, height: 300, transparentCorner: true))
        #expect(ImageCompressor.target(forSourceType: "public.png", inputExtension: "png", isOpaque: false, format: .heic)?.flattensAlpha == false)

        guard case .compressed(let output, _) = try ImageCompressor.compress(input, preset: .balanced, keepsMetadata: false, format: .heic) else {
            Issue.record("expected a compressed result")
            return
        }
        #expect(output.lastPathComponent == "logo-pixpress.heic")
        let image = try #require(CGImageSourceCreateWithURL(output as CFURL, nil).flatMap { CGImageSourceCreateImageAtIndex($0, 0, nil) })
        #expect(!ImageCompressor.isOpaque(image))
    }
}
