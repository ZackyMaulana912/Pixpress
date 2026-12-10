import AVFoundation
import Foundation
import Synchronization
import Testing
@testable import Pixpress

struct VideoCompressorTests {
    @Test func becomesASmallerHevcMp4AtTheSameResolution() async throws {
        let files = try TestFiles()
        defer { files.remove() }
        let input = try await files.writeVideo("klip.mov")
        let originalSize = TestFiles.byteCount(of: input)

        let result = try await VideoCompressor.compress(input, preset: .balanced, keepsMetadata: false)

        guard case .compressed(let output, let byteCount) = result else {
            Issue.record("expected a compressed result, got \(result)")
            return
        }
        #expect(output.lastPathComponent == "klip-pixpress.mp4")
        #expect(files.contents() == ["klip-pixpress.mp4", "klip.mov"])
        let target = Double(originalSize) * (1 - CompressionPreset.balanced.targetReduction)
        #expect(Double(byteCount) <= target * 1.05)
        #expect(Double(byteCount) >= target * 0.8)

        let info = try await TestFiles.videoInfo(of: output)
        #expect(info.codec == kCMVideoCodecType_HEVC)
        #expect(info.width == 640 && info.height == 360)
        #expect(abs(info.seconds - 2) < 0.1)
    }

    @Test func strongerPresetsGiveSmallerFiles() async throws {
        let files = try TestFiles()
        defer { files.remove() }
        let input = try await files.writeVideo("klip.mov")

        var sizes: [Int64] = []
        for preset in CompressionPreset.allCases {
            let result = try await VideoCompressor.compress(input, preset: preset, keepsMetadata: false)
            guard case .compressed(_, let byteCount) = result else {
                Issue.record("expected a compressed result for \(preset), got \(result)")
                return
            }
            sizes.append(byteCount)
        }
        #expect(sizes == sizes.sorted(by: >))
    }

    @Test func videoThatIsAlreadySmallIsLeftAlone() async throws {
        let files = try TestFiles()
        defer { files.remove() }
        let input = try await files.writeVideo("kecil.mp4", bitrate: 80_000, codec: .hevc, fileType: .mp4)

        let result = try await VideoCompressor.compress(input, preset: .maximum, keepsMetadata: false)

        #expect(result == .alreadyOptimal)
        #expect(files.contents() == ["kecil.mp4"])
    }

    @Test func portraitVideoStaysPortrait() async throws {
        let files = try TestFiles()
        defer { files.remove() }
        let portrait = CGAffineTransform(a: 0, b: 1, c: -1, d: 0, tx: 360, ty: 0)
        let input = try await files.writeVideo("potret.mov", transform: portrait)

        let result = try await VideoCompressor.compress(input, preset: .balanced, keepsMetadata: false)

        let output = try #require(result.output)
        let info = try await TestFiles.videoInfo(of: output)
        #expect(info.transform == portrait)
        #expect(info.width == 640 && info.height == 360)
    }

    @Test func hdrVideoStaysHdr() async throws {
        let files = try TestFiles()
        defer { files.remove() }
        let input = try await files.writeVideo(
            "hdr.mov", bitrate: 6_000_000, codec: .hevc,
            colorProperties: [
                AVVideoColorPrimariesKey: AVVideoColorPrimaries_ITU_R_2020,
                AVVideoTransferFunctionKey: AVVideoTransferFunction_ITU_R_2100_HLG,
                AVVideoYCbCrMatrixKey: AVVideoYCbCrMatrix_ITU_R_2020,
            ],
            tenBit: true
        )
        #expect(try await TestFiles.videoInfo(of: input).isHDR)

        let result = try await VideoCompressor.compress(input, preset: .balanced, keepsMetadata: false)

        let info = try await TestFiles.videoInfo(of: try #require(result.output))
        #expect(info.isHDR)
        #expect(info.bitsPerComponent == 10)
        #expect(info.colorPrimaries == AVVideoColorPrimaries_ITU_R_2020)
        #expect(info.transferFunction == AVVideoTransferFunction_ITU_R_2100_HLG)
    }

    @Test func sdrColorsKeepTheirLabel() async throws {
        let files = try TestFiles()
        defer { files.remove() }
        let input = try await files.writeVideo("sdr.mov", colorProperties: [
            AVVideoColorPrimariesKey: AVVideoColorPrimaries_P3_D65,
            AVVideoTransferFunctionKey: AVVideoTransferFunction_ITU_R_709_2,
            AVVideoYCbCrMatrixKey: AVVideoYCbCrMatrix_ITU_R_709_2,
        ])

        let result = try await VideoCompressor.compress(input, preset: .balanced, keepsMetadata: false)

        let info = try await TestFiles.videoInfo(of: try #require(result.output))
        #expect(!info.isHDR)
        #expect(info.colorPrimaries == AVVideoColorPrimaries_P3_D65)
    }

    @Test func locationIsRemovedByDefault() async throws {
        let files = try TestFiles()
        defer { files.remove() }
        let input = try await files.writeVideo("klip.mov", metadata: TestFiles.sampleVideoMetadata())
        #expect(try await TestFiles.metadataKeys(of: input).contains(.commonKeyLocation))

        let result = try await VideoCompressor.compress(input, preset: .balanced, keepsMetadata: false)

        let output = try #require(result.output)
        #expect(try await TestFiles.metadataKeys(of: output).isEmpty)
    }

    /// .mp4 has no place for the camera model, but location and date stay.
    @Test func locationAndDateStayWhenChosen() async throws {
        let files = try TestFiles()
        defer { files.remove() }
        let input = try await files.writeVideo("klip.mov", metadata: TestFiles.sampleVideoMetadata())

        let result = try await VideoCompressor.compress(input, preset: .balanced, keepsMetadata: true)

        let output = try #require(result.output)
        let kept = try await TestFiles.metadataKeys(of: output)
        #expect(kept.contains(.commonKeyLocation))
        #expect(kept.contains(.commonKeyCreationDate))
    }

    @Test func reportsProgressInWholePercents() async throws {
        let files = try TestFiles()
        defer { files.remove() }
        let input = try await files.writeVideo("klip.mov")
        let reports = Mutex<[Double]>([])

        _ = try await VideoCompressor.compress(input, preset: .balanced, keepsMetadata: false) { fraction in
            reports.withLock { $0.append(fraction) }
        }

        let values = reports.withLock { $0 }
        #expect(values.count > 10)
        #expect(values == values.sorted())
        #expect(Set(values).count == values.count)
        #expect(values.allSatisfy { abs(($0 * 100).rounded() - $0 * 100) < 1e-9 })
        #expect((values.last ?? 0) >= 0.95)
    }

    @Test func stopsWhenCancelledAndLeavesNothingBehind() async throws {
        let files = try TestFiles()
        defer { files.remove() }
        let input = try await files.writeVideo("klip.mov", width: 1280, height: 720, seconds: 6)
        let (started, signal) = AsyncStream<Void>.makeStream()

        let task = Task {
            try await VideoCompressor.compress(input, preset: .balanced, keepsMetadata: false) { _ in
                signal.yield()
            }
        }
        for await _ in started { break }
        task.cancel()

        await #expect(throws: CancellationError.self) { try await task.value }
        #expect(files.contents() == ["klip.mov"])
    }

    @Test func brokenVideoFailsWithAClearMessage() async throws {
        let files = try TestFiles()
        defer { files.remove() }
        let broken = files.url("rusak.mov")
        try Data("bukan video".utf8).write(to: broken)

        await #expect(throws: CompressionError.unreadable) {
            try await VideoCompressor.compress(broken, preset: .balanced, keepsMetadata: false)
        }
        #expect(files.contents() == ["rusak.mov"])
    }
}

struct VideoSoundTests {
    @Test func aacSoundIsCopiedAsItIs() async throws {
        let files = try TestFiles()
        defer { files.remove() }
        let input = try await files.writeVideoWithSound("klip.mov", sound: .aac(bitrate: 96_000))

        let result = try await VideoCompressor.compress(input, preset: .balanced, keepsMetadata: false)

        let output = try #require(result.output)
        let sound = try #require(try await TestFiles.soundInfo(of: output))
        let original = try #require(try await TestFiles.soundInfo(of: input))
        #expect(sound.format == kAudioFormatMPEG4AAC)
        #expect(sound.bitsPerSecond == original.bitsPerSecond)
        #expect(abs(sound.seconds - 2) < 0.1)
    }

    @Test func otherSoundBecomesAac() async throws {
        let files = try TestFiles()
        defer { files.remove() }
        let input = try await files.writeVideoWithSound("klip.mov", sound: .pcm)

        let result = try await VideoCompressor.compress(input, preset: .balanced, keepsMetadata: false)

        let output = try #require(result.output)
        let sound = try #require(try await TestFiles.soundInfo(of: output))
        #expect(sound.format == kAudioFormatMPEG4AAC)
        #expect(sound.channels == 2)
        #expect(abs(sound.seconds - 2) < 0.1)
    }

    @Test func monoSoundStaysMono() async throws {
        let files = try TestFiles()
        defer { files.remove() }
        let input = try await files.writeVideoWithSound("klip.mov", sound: .pcm, channels: 1)

        let result = try await VideoCompressor.compress(input, preset: .balanced, keepsMetadata: false)

        let output = try #require(result.output)
        let sound = try #require(try await TestFiles.soundInfo(of: output))
        #expect(sound.channels == 1)
    }

    @Test func soundOnlyMovieFailsWithAClearMessage() async throws {
        let files = try TestFiles()
        defer { files.remove() }
        let input = try await files.writeVideoWithSound("suara.mov", sound: .aac(bitrate: 96_000), withPicture: false)

        await #expect(throws: CompressionError.noVideoTrack) {
            try await VideoCompressor.compress(input, preset: .balanced, keepsMetadata: false)
        }
        #expect(files.contents() == ["suara.mov"])
    }
}

private extension CompressionResult {
    var output: URL? {
        if case .compressed(let output, _) = self { return output }
        return nil
    }
}
