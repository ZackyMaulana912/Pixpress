import AVFoundation

/// How the sound of a video goes into the compressed file. AAC, which almost
/// every phone and camera records, is copied as it is. Anything else is
/// decoded and encoded to AAC, which every player can handle in an .mp4.
struct VideoAudio {
    static let stereoBitrate = 128_000
    static let monoBitrate = 64_000
    static let maxSampleRate = 48_000.0

    let readerSettings: [String: Any]?
    let writerSettings: [String: Any]?
    let formatHint: CMFormatDescription?
    let bitsPerSecond: Double

    private static let copiedFormats: Set<AudioFormatID> = [
        kAudioFormatMPEG4AAC, kAudioFormatMPEG4AAC_HE, kAudioFormatMPEG4AAC_HE_V2,
    ]

    static func plan(for track: AVAssetTrack) async throws -> VideoAudio {
        let (formats, dataRate) = try await track.load(.formatDescriptions, .estimatedDataRate)
        let format = formats.first
        let description = format.flatMap { CMAudioFormatDescriptionGetStreamBasicDescription($0)?.pointee }

        if let format, let description, copiedFormats.contains(description.mFormatID) {
            return VideoAudio(readerSettings: nil, writerSettings: nil, formatHint: format, bitsPerSecond: Double(dataRate))
        }

        let channels = description.map { Int($0.mChannelsPerFrame) } == 1 ? 1 : 2
        let sampleRate = min(description.map(\.mSampleRate).flatMap { $0 > 0 ? $0 : nil } ?? maxSampleRate, maxSampleRate)
        let bitrate = channels == 1 ? monoBitrate : stereoBitrate
        return VideoAudio(
            readerSettings: [
                AVFormatIDKey: kAudioFormatLinearPCM,
                AVNumberOfChannelsKey: channels,
                AVSampleRateKey: sampleRate,
            ],
            writerSettings: [
                AVFormatIDKey: kAudioFormatMPEG4AAC,
                AVNumberOfChannelsKey: channels,
                AVSampleRateKey: sampleRate,
                AVEncoderBitRateKey: bitrate,
            ],
            formatHint: nil,
            bitsPerSecond: Double(bitrate)
        )
    }
}
