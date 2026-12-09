import AVFoundation

/// Re-encodes a video to HEVC in an .mp4 at the same resolution. The size
/// target is reached through the bitrate, in a single pass.
enum VideoCompressor {
    static let pathExtension = "mp4"

    static func compress(_ input: URL, preset: CompressionPreset, keepsMetadata: Bool) async throws -> CompressionResult {
        let asset = AVURLAsset(url: input)
        guard let (duration, isProtected) = try? await asset.load(.duration, .hasProtectedContent) else {
            throw CompressionError.unreadable
        }
        guard !isProtected else { throw CompressionError.protectedVideo }
        guard let videoTrack = try? await asset.loadTracks(withMediaType: .video).first else {
            throw CompressionError.noVideoTrack
        }
        guard let (naturalSize, frameRate) = try? await videoTrack.load(.naturalSize, .nominalFrameRate) else {
            throw CompressionError.unreadable
        }

        let width = Int(naturalSize.width.rounded())
        let height = Int(naturalSize.height.rounded())
        let bitrate = VideoBitrate.target(
            originalBytes: CompressionOutput.byteCount(of: input) ?? 0,
            seconds: duration.seconds,
            audioBitsPerSecond: 0,
            width: width,
            height: height,
            frameRate: Double(frameRate),
            preset: preset
        )

        let temporary = try CompressionOutput.temporaryURL(nextTo: input, pathExtension: pathExtension)
        defer { CompressionOutput.discardTemporary(temporary) }

        guard let reader = try? AVAssetReader(asset: asset) else { throw CompressionError.unreadable }
        let videoOutput = AVAssetReaderTrackOutput(track: videoTrack, outputSettings: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange,
        ])
        videoOutput.alwaysCopiesSampleData = false

        let writer = try AVAssetWriter(outputURL: temporary, fileType: .mp4)
        writer.shouldOptimizeForNetworkUse = true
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

        // The providers and receivers add their output and input themselves.
        let videoProvider = reader.outputProvider(for: videoOutput)
        let videoReceiver = writer.inputReceiver(for: videoInput)
        do {
            try reader.start()
            try writer.start()
            writer.startSession(atSourceTime: .zero)
            try await SampleTransfer.copy(from: videoProvider, to: videoReceiver)
        } catch {
            reader.cancelReading()
            writer.cancelWriting()
            throw reader.status == .failed ? CompressionError.unreadable : CompressionError.writeFailed
        }
        await writer.finishWriting()
        guard writer.status == .completed else { throw CompressionError.writeFailed }
        return try CompressionOutput.finish(temporary: temporary, input: input, pathExtension: pathExtension)
    }
}
