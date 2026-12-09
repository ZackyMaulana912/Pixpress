import Testing
@testable import Pixpress

struct VideoBitrateTests {
    private func bitrate(_ preset: CompressionPreset, audio: Double = 0, frameRate: Double = 30) -> Int {
        // 100 MB over 100 seconds, so the original averages 8 Mbps.
        VideoBitrate.target(
            originalBytes: 100_000_000, seconds: 100, audioBitsPerSecond: audio,
            width: 1920, height: 1080, frameRate: frameRate, preset: preset
        )
    }

    @Test func followsThePresetTarget() {
        #expect(abs(bitrate(.light) - Int(8_000_000 * 0.75 * VideoBitrate.headroom)) <= 1)
        #expect(abs(bitrate(.balanced) - Int(8_000_000 * 0.55 * VideoBitrate.headroom)) <= 1)
        #expect(abs(bitrate(.maximum) - Int(8_000_000 * 0.25 * VideoBitrate.headroom)) <= 1)
    }

    @Test func leavesRoomForTheSound() {
        #expect(abs(bitrate(.balanced, audio: 128_000) - (bitrate(.balanced) - 128_000)) <= 1)
    }

    @Test func doesNotGoBelowTheQualityFloor() {
        let floor = Int(1920 * 1080 * 30 * VideoBitrate.minimumBitsPerPixel)
        let tiny = VideoBitrate.target(
            originalBytes: 1_000_000, seconds: 100, audioBitsPerSecond: 0,
            width: 1920, height: 1080, frameRate: 30, preset: .maximum
        )
        #expect(tiny == floor)
    }

    @Test func unknownFrameRateUsesThirty() {
        let unknown = VideoBitrate.target(
            originalBytes: 1_000_000, seconds: 100, audioBitsPerSecond: 0,
            width: 1920, height: 1080, frameRate: 0, preset: .maximum
        )
        #expect(unknown == Int(1920 * 1080 * VideoBitrate.fallbackFrameRate * VideoBitrate.minimumBitsPerPixel))
    }
}
