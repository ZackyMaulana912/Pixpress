import AVFoundation

/// Adds a sine tone to test videos, in the formats cameras commonly record.
extension TestFiles {
    enum SoundFormat {
        case aac(bitrate: Int)
        case pcm
    }

    /// A test video with a sound track, or a sound-only movie when `withPicture` is false.
    func writeVideoWithSound(
        _ name: String,
        sound: SoundFormat,
        channels: Int = 2,
        withPicture: Bool = true,
        seconds: Double = 2
    ) async throws -> URL {
        let picture = try await writeVideo("gambar-\(UUID().uuidString).mov", seconds: seconds)
        let tone = try writeTone("suara-\(UUID().uuidString)", format: sound, channels: channels, seconds: seconds)
        defer {
            try? FileManager.default.removeItem(at: picture)
            try? FileManager.default.removeItem(at: tone)
        }

        let composition = AVMutableComposition()
        var sources: [(URL, AVMediaType)] = [(tone, .audio)]
        if withPicture { sources.append((picture, .video)) }
        for (url, type) in sources {
            let asset = AVURLAsset(url: url)
            let track = try await asset.loadTracks(withMediaType: type).first!
            let range = CMTimeRange(start: .zero, duration: try await asset.load(.duration))
            let target = composition.addMutableTrack(withMediaType: type, preferredTrackID: kCMPersistentTrackID_Invalid)!
            try target.insertTimeRange(range, of: track, at: .zero)
        }

        let url = url(name)
        let session = AVAssetExportSession(asset: composition, presetName: AVAssetExportPresetPassthrough)!
        try await session.export(to: url, as: .mov)
        return url
    }

    private func writeTone(_ name: String, format: SoundFormat, channels: Int, seconds: Double) throws -> URL {
        let sampleRate = 44_100.0
        let (settings, pathExtension): ([String: Any], String) = switch format {
        case .aac(let bitrate):
            ([AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: sampleRate,
              AVNumberOfChannelsKey: channels, AVEncoderBitRateKey: bitrate], "m4a")
        case .pcm:
            ([AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: sampleRate, AVNumberOfChannelsKey: channels,
              AVLinearPCMBitDepthKey: 16, AVLinearPCMIsFloatKey: false, AVLinearPCMIsBigEndianKey: false], "caf")
        }
        let url = url(name).appendingPathExtension(pathExtension)
        let file = try AVAudioFile(forWriting: url, settings: settings, commonFormat: .pcmFormatFloat32, interleaved: false)
        let frameCount = AVAudioFrameCount(sampleRate * seconds)
        let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: frameCount)!
        buffer.frameLength = frameCount
        for channel in 0..<channels {
            let samples = buffer.floatChannelData![channel]
            for frame in 0..<Int(frameCount) {
                samples[frame] = Float(0.3 * sin(2 * Double.pi * 440 * Double(frame) / sampleRate))
            }
        }
        try file.write(from: buffer)
        file.close()
        return url
    }

    struct SoundInfo {
        let format: AudioFormatID
        let channels: Int
        let bitsPerSecond: Float
        let seconds: Double
    }

    static func soundInfo(of url: URL) async throws -> SoundInfo? {
        let asset = AVURLAsset(url: url)
        guard let track = try await asset.loadTracks(withMediaType: .audio).first else { return nil }
        let (formats, dataRate, range) = try await track.load(.formatDescriptions, .estimatedDataRate, .timeRange)
        let description = CMAudioFormatDescriptionGetStreamBasicDescription(formats.first!)!.pointee
        return SoundInfo(
            format: description.mFormatID,
            channels: Int(description.mChannelsPerFrame),
            bitsPerSecond: dataRate,
            seconds: range.duration.seconds
        )
    }
}
