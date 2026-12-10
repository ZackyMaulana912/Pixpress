import AVFoundation

/// Moves samples from one reader output to one writer input until the
/// output runs dry, then tells the input it is finished. Stops with
/// `CancellationError` as soon as the task is cancelled.
enum SampleTransfer {
    typealias Provider = AVAssetReaderOutput.Provider<CMReadySampleBuffer<CMSampleBuffer.DynamicContent>>
    typealias Receiver = AVAssetWriterInput.SampleBufferReceiver

    static func copy(
        from provider: sending Provider,
        to receiver: sending Receiver,
        onSample: (CMTime) -> Void = { _ in }
    ) async throws {
        while let sample = try await provider.next() {
            try Task.checkCancellation()
            try await receiver.append(sample)
            onSample(sample.presentationTimeStamp)
        }
        receiver.finish()
    }

    static func copyIfPresent(from provider: sending Provider?, to receiver: sending Receiver?) async throws {
        guard let provider, let receiver else { return }
        try await copy(from: provider, to: receiver)
    }
}
