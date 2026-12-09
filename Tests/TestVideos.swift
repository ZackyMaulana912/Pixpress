import AVFoundation
import CoreGraphics
import CoreVideo

/// Short throwaway videos for tests: a moving gradient with fine noise, so the
/// encoder has real detail to spend bits on, like footage from a phone.
extension TestFiles {
    func writeVideo(
        _ name: String,
        width: Int = 640,
        height: Int = 360,
        seconds: Double = 2,
        frameRate: Int32 = 30,
        bitrate: Int = 8_000_000,
        codec: AVVideoCodecType = .h264,
        fileType: AVFileType = .mov,
        transform: CGAffineTransform = .identity
    ) async throws -> URL {
        let url = url(name)
        let writer = try AVAssetWriter(outputURL: url, fileType: fileType)
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: codec,
            AVVideoWidthKey: width,
            AVVideoHeightKey: height,
            AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: bitrate],
        ])
        input.expectsMediaDataInRealTime = false
        input.transform = transform
        let receiver = writer.inputPixelBufferReceiver(for: input, pixelBufferAttributes: nil)
        try writer.start()
        writer.startSession(atSourceTime: .zero)

        let frameCount = Int(seconds * Double(frameRate))
        for frame in 0..<frameCount {
            let buffer = Self.makeFrame(width: width, height: height, shift: Double(frame) / Double(frameCount))
            try await receiver.append(CVReadOnlyPixelBuffer(unsafeBuffer: buffer), with: CMTime(value: CMTimeValue(frame), timescale: frameRate))
        }
        receiver.finish()
        await writer.finishWriting()
        guard writer.status == .completed else { throw writer.error ?? CocoaError(.fileWriteUnknown) }
        return url
    }

    private static func makeFrame(width: Int, height: Int, shift: Double) -> CVPixelBuffer {
        var created: CVPixelBuffer?
        let attributes = [kCVPixelBufferIOSurfacePropertiesKey: [:]] as CFDictionary
        CVPixelBufferCreate(nil, width, height, kCVPixelFormatType_32BGRA, attributes, &created)
        let buffer = created!
        CVPixelBufferLockBaseAddress(buffer, [])
        defer { CVPixelBufferUnlockBaseAddress(buffer, []) }
        let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!
        let context = CGContext(
            data: CVPixelBufferGetBaseAddress(buffer), width: width, height: height, bitsPerComponent: 8,
            bytesPerRow: CVPixelBufferGetBytesPerRow(buffer), space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
        )!
        let gradient = CGGradient(
            colorsSpace: colorSpace,
            colors: [
                CGColor(red: 0.1, green: 0.3 + 0.4 * shift, blue: 0.8, alpha: 1),
                CGColor(red: 0.9, green: 0.6, blue: 0.3, alpha: 1),
            ] as CFArray,
            locations: [0, 1]
        )!
        context.drawLinearGradient(
            gradient, start: CGPoint(x: shift * Double(width), y: 0), end: CGPoint(x: width, y: height),
            options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
        )
        var generator = SystemRandomNumberGenerator()
        for _ in 0..<(width * height / 80) {
            context.setFillColor(
                red: .random(in: 0...1, using: &generator), green: .random(in: 0...1, using: &generator),
                blue: .random(in: 0...1, using: &generator), alpha: 0.35
            )
            context.fill(CGRect(
                x: .random(in: 0..<Double(width), using: &generator),
                y: .random(in: 0..<Double(height), using: &generator),
                width: 2, height: 2
            ))
        }
        return buffer
    }

    struct VideoInfo {
        let codec: FourCharCode?
        let width: Int
        let height: Int
        let seconds: Double
        let transform: CGAffineTransform
    }

    static func videoInfo(of url: URL) async throws -> VideoInfo {
        let asset = AVURLAsset(url: url)
        let duration = try await asset.load(.duration)
        let track = try await asset.loadTracks(withMediaType: .video).first!
        let (size, formats, transform) = try await track.load(.naturalSize, .formatDescriptions, .preferredTransform)
        return VideoInfo(
            codec: formats.first.map(CMFormatDescriptionGetMediaSubType),
            width: Int(size.width),
            height: Int(size.height),
            seconds: duration.seconds,
            transform: transform
        )
    }
}
