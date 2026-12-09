import Foundation

/// Picks the video bitrate that lands the whole file near the preset's size
/// target. The encoder aims for an average, so the real size varies a little.
enum VideoBitrate {
    /// Room for the container and for the encoder going slightly over.
    static let headroom = 0.95
    /// Below this many bits per pixel per frame, HEVC turns visibly blocky,
    /// so very small targets are not chased all the way down.
    static let minimumBitsPerPixel = 0.02
    static let fallbackFrameRate = 30.0

    static func target(
        originalBytes: Int64,
        seconds: Double,
        audioBitsPerSecond: Double,
        width: Int,
        height: Int,
        frameRate: Double,
        preset: CompressionPreset
    ) -> Int {
        let frameRate = frameRate > 0 ? frameRate : fallbackFrameRate
        let floor = Double(width * height) * frameRate * minimumBitsPerPixel
        guard seconds > 0 else { return Int(floor) }
        let targetBits = Double(originalBytes) * 8 * (1 - preset.targetReduction) * headroom
        let videoBitsPerSecond = targetBits / seconds - audioBitsPerSecond
        return Int(max(videoBitsPerSecond, floor))
    }
}
