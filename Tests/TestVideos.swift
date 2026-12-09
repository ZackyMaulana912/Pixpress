import AVFoundation
import CoreGraphics
import CoreVideo
import VideoToolbox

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
        transform: CGAffineTransform = .identity,
        colorProperties: [String: String]? = nil,
        tenBit: Bool = false,
        metadata: [AVMetadataItem] = []
    ) async throws -> URL {
        let url = url(name)
        let writer = try AVAssetWriter(outputURL: url, fileType: fileType)
        writer.metadata = metadata
        var settings: [String: Any] = [
            AVVideoCodecKey: codec,
            AVVideoWidthKey: width,
            AVVideoHeightKey: height,
            AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: bitrate],
        ]
        settings[AVVideoColorPropertiesKey] = colorProperties
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: settings)
        input.expectsMediaDataInRealTime = false
        input.transform = transform
        let receiver = writer.inputPixelBufferReceiver(for: input, pixelBufferAttributes: nil)
        try writer.start()
        writer.startSession(atSourceTime: .zero)

        let frameCount = Int(seconds * Double(frameRate))
        for frame in 0..<frameCount {
            let buffer = Self.makeFrame(
                width: width, height: height, shift: Double(frame) / Double(frameCount),
                tenBitColors: tenBit ? colorProperties ?? [:] : nil
            )
            try await receiver.append(CVReadOnlyPixelBuffer(unsafeBuffer: buffer), with: CMTime(value: CMTimeValue(frame), timescale: frameRate))
        }
        receiver.finish()
        await writer.finishWriting()
        guard writer.status == .completed else { throw writer.error ?? CocoaError(.fileWriteUnknown) }
        return url
    }

    private static func makeFrame(width: Int, height: Int, shift: Double, tenBitColors: [String: String]?) -> CVPixelBuffer {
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
        return tenBitColors.map { tenBitCopy(of: buffer, colorProperties: $0) } ?? buffer
    }

    /// 10-bit frames tagged with the given colors, as an HDR camera delivers them.
    private static func tenBitCopy(of source: CVPixelBuffer, colorProperties: [String: String]) -> CVPixelBuffer {
        var created: CVPixelBuffer?
        CVPixelBufferCreate(
            nil, CVPixelBufferGetWidth(source), CVPixelBufferGetHeight(source),
            kCVPixelFormatType_420YpCbCr10BiPlanarVideoRange,
            [kCVPixelBufferIOSurfacePropertiesKey: [:]] as CFDictionary, &created
        )
        let buffer = created!
        let attachments: [(String, CFString)] = [
            (AVVideoColorPrimariesKey, kCVImageBufferColorPrimariesKey),
            (AVVideoTransferFunctionKey, kCVImageBufferTransferFunctionKey),
            (AVVideoYCbCrMatrixKey, kCVImageBufferYCbCrMatrixKey),
        ]
        for (setting, key) in attachments {
            if let value = colorProperties[setting] {
                CVBufferSetAttachment(buffer, key, value as CFString, .shouldPropagate)
            }
        }
        var transfer: VTPixelTransferSession?
        VTPixelTransferSessionCreate(allocator: nil, pixelTransferSessionOut: &transfer)
        VTPixelTransferSessionTransferImage(transfer!, from: source, to: buffer)
        VTPixelTransferSessionInvalidate(transfer!)
        return buffer
    }

    /// What an iPhone writes into a video: where it was taken and on what.
    static func sampleVideoMetadata() -> [AVMetadataItem] {
        func item(_ identifier: AVMetadataIdentifier, _ value: String) -> AVMetadataItem {
            let item = AVMutableMetadataItem()
            item.identifier = identifier
            item.value = value as NSString
            item.dataType = kCMMetadataBaseDataType_UTF8 as String
            return item
        }
        return [
            item(.quickTimeMetadataLocationISO6709, "-06.2000+106.8000/"),
            item(.quickTimeMetadataCreationDate, "2026-12-09T10:00:00+0700"),
            item(.quickTimeMetadataModel, "TestCam"),
        ]
    }

    /// By meaning rather than by format, since .mp4 stores location and date
    /// in its own way.
    static func metadataKeys(of url: URL) async throws -> Set<AVMetadataKey> {
        let items = try await AVURLAsset(url: url).load(.metadata)
        return Set(items.compactMap(\.commonKey))
    }

    struct VideoInfo {
        let codec: FourCharCode?
        let width: Int
        let height: Int
        let seconds: Double
        let transform: CGAffineTransform
        let isHDR: Bool
        let colorPrimaries: String?
        let transferFunction: String?
        let bitsPerComponent: Int?
    }

    static func videoInfo(of url: URL) async throws -> VideoInfo {
        let asset = AVURLAsset(url: url)
        let duration = try await asset.load(.duration)
        let track = try await asset.loadTracks(withMediaType: .video).first!
        let (size, formats, transform, characteristics) = try await track.load(
            .naturalSize, .formatDescriptions, .preferredTransform, .mediaCharacteristics
        )
        func colorValue(_ key: CFString) -> String? {
            formats.first.flatMap { CMFormatDescriptionGetExtension($0, extensionKey: key) as? String }
        }
        return VideoInfo(
            codec: formats.first.map(CMFormatDescriptionGetMediaSubType),
            width: Int(size.width),
            height: Int(size.height),
            seconds: duration.seconds,
            transform: transform,
            isHDR: characteristics.contains(.containsHDRVideo),
            colorPrimaries: colorValue(kCMFormatDescriptionExtension_ColorPrimaries),
            transferFunction: colorValue(kCMFormatDescriptionExtension_TransferFunction),
            bitsPerComponent: formats.first.flatMap {
                CMFormatDescriptionGetExtension($0, extensionKey: kCMFormatDescriptionExtension_BitsPerComponent) as? Int
            }
        )
    }
}
