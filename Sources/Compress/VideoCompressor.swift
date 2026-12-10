import AVFoundation

/// Re-encodes a video to HEVC in an .mp4 at the same resolution. The size
/// target is reached through the bitrate, in a single pass.
enum VideoCompressor {
    static let pathExtension = "mp4"

    /// `progress` goes from 0 to 1 as the picture is encoded, in whole percents.
    static func compress(
        _ input: URL,
        preset: CompressionPreset,
        keepsMetadata: Bool,
        progress: @escaping @Sendable (Double) -> Void = { _ in }
    ) async throws -> CompressionResult {
        let asset = AVURLAsset(url: input)
        guard let (duration, isProtected) = try? await asset.load(.duration, .hasProtectedContent) else {
            throw CompressionError.unreadable
        }
        guard !isProtected else { throw CompressionError.protectedVideo }
        guard let videoTrack = try? await asset.loadTracks(withMediaType: .video).first else {
            throw CompressionError.noVideoTrack
        }
        guard let (naturalSize, frameRate, transform, formats) = try? await videoTrack.load(
            .naturalSize, .nominalFrameRate, .preferredTransform, .formatDescriptions
        ) else {
            throw CompressionError.unreadable
        }

        let color = VideoColor(format: formats.first)
        let audioTrack = try? await asset.loadTracks(withMediaType: .audio).first
        let audio = try await audioPlan(for: audioTrack)

        let width = Int(naturalSize.width.rounded())
        let height = Int(naturalSize.height.rounded())
        let bitrate = VideoBitrate.target(
            originalBytes: CompressionOutput.byteCount(of: input) ?? 0,
            seconds: duration.seconds,
            audioBitsPerSecond: audio?.bitsPerSecond ?? 0,
            width: width,
            height: height,
            frameRate: Double(frameRate),
            preset: preset
        )

        let temporary = try CompressionOutput.temporaryURL(nextTo: input, pathExtension: pathExtension)
        defer { CompressionOutput.discardTemporary(temporary) }

        guard let reader = try? AVAssetReader(asset: asset) else { throw CompressionError.unreadable }
        let videoOutput = AVAssetReaderTrackOutput(track: videoTrack, outputSettings: [
            kCVPixelBufferPixelFormatTypeKey as String: color.pixelFormat,
        ])
        videoOutput.alwaysCopiesSampleData = false

        let writer = try AVAssetWriter(outputURL: temporary, fileType: .mp4)
        writer.shouldOptimizeForNetworkUse = true
        // Location and recording date. A new writer starts with none, and .mp4
        // has no place for the camera model, so that one is always dropped.
        if keepsMetadata, let metadata = try? await asset.load(.metadata) {
            writer.metadata = metadata
        }
        let videoInput = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.hevc,
            AVVideoWidthKey: width,
            AVVideoHeightKey: height,
            AVVideoCompressionPropertiesKey: [
                AVVideoAverageBitRateKey: bitrate,
                AVVideoExpectedSourceFrameRateKey: frameRate > 0 ? Double(frameRate) : VideoBitrate.fallbackFrameRate,
            ],
        ])
        videoInput.expectsMediaDataInRealTime = false
        // Phones store portrait video as landscape frames plus a rotation.
        videoInput.transform = transform

        // The providers and receivers add their output and input themselves.
        let videoProvider = reader.outputProvider(for: videoOutput)
        let videoReceiver = writer.inputReceiver(for: videoInput)
        var audioProvider: SampleTransfer.Provider?
        var audioReceiver: SampleTransfer.Receiver?
        if let audioTrack, let audio {
            let audioOutput = AVAssetReaderTrackOutput(track: audioTrack, outputSettings: audio.readerSettings)
            audioOutput.alwaysCopiesSampleData = false
            let audioInput = AVAssetWriterInput(
                mediaType: .audio, outputSettings: audio.writerSettings, sourceFormatHint: audio.formatHint
            )
            audioInput.expectsMediaDataInRealTime = false
            audioProvider = reader.outputProvider(for: audioOutput)
            audioReceiver = writer.inputReceiver(for: audioInput)
        }
        do {
            try reader.start()
            try writer.start()
            writer.startSession(atSourceTime: .zero)
            // Both run at once, since the writer interleaves the tracks and
            // waits for whichever one falls behind.
            let seconds = duration.seconds
            var lastPercent = -1
            async let video: Void = SampleTransfer.copy(from: videoProvider, to: videoReceiver) { time in
                guard seconds > 0 else { return }
                let percent = min(Int(time.seconds / seconds * 100), 100)
                guard percent > lastPercent else { return }
                lastPercent = percent
                progress(Double(percent) / 100)
            }
            async let sound: Void = SampleTransfer.copyIfPresent(from: audioProvider, to: audioReceiver)
            try await video
            try await sound
        } catch {
            reader.cancelReading()
            writer.cancelWriting()
            if error is CancellationError || Task.isCancelled { throw CancellationError() }
            throw reader.status == .failed ? CompressionError.unreadable : CompressionError.writeFailed
        }
        await writer.finishWriting()
        guard writer.status == .completed else { throw CompressionError.writeFailed }
        return try CompressionOutput.finish(temporary: temporary, input: input, pathExtension: pathExtension)
    }

    /// A video with sound that cannot be read fails, rather than quietly losing its sound.
    private static func audioPlan(for track: AVAssetTrack?) async throws -> VideoAudio? {
        guard let track else { return nil }
        do {
            return try await VideoAudio.plan(for: track)
        } catch {
            throw CompressionError.unreadable
        }
    }
}
