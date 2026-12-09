import AVFoundation
import Foundation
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
