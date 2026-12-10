import Foundation
import UniformTypeIdentifiers

/// Runs waiting jobs in the background, at most `maxConcurrent` at a time.
/// Only one upscale runs at once, since upscaling uses a lot of memory and the
/// Neural Engine, and only one video, since every video shares the same
/// hardware encoder. Each job reports its own outcome, so one failure never
/// stops the others.
@MainActor
final class JobQueue {
    static let maxConcurrent = 2
    static let maxConcurrentUpscales = 1
    static let maxConcurrentVideos = 1

    private let model: PanelModel
    private let settings: AppSettings
    private var runningCount = 0
    private var runningUpscales = 0
    private var runningVideos = 0
    private var tasks: [FileJob.ID: Task<Void, Never>] = [:]

    init(model: PanelModel, settings: AppSettings) {
        self.model = model
        self.settings = settings
    }

    @discardableResult
    func add(_ urls: [URL]) -> Bool {
        let added = model.add(
            urls, preset: settings.preset, scale: settings.upscaleScale, outputFormat: settings.outputFormat
        )
        if added { startWaitingJobs() }
        return added
    }

    /// A waiting file is skipped at once. A running video or upscale stops at
    /// its next checkpoint and leaves no file behind. Photos and PDFs finish
    /// too quickly to stop, so they keep their result.
    func cancel(_ id: FileJob.ID) {
        switch model.job(withID: id)?.state {
        case .waiting: model.update(id, to: .cancelled)
        case .processing: tasks[id]?.cancel()
        default: break
        }
    }

    private func canStart(_ job: FileJob) -> Bool {
        guard job.state == .waiting else { return false }
        if job.mode == .upscale { return runningUpscales < Self.maxConcurrentUpscales }
        if job.isVideo { return runningVideos < Self.maxConcurrentVideos }
        return true
    }

    private static func isVideoCompress(_ job: FileJob) -> Bool {
        job.mode == .compress && job.isVideo
    }

    private func startWaitingJobs() {
        while runningCount < Self.maxConcurrent, let job = model.jobs.first(where: canStart) {
            model.update(job.id, to: .processing)
            runningCount += 1
            if job.mode == .upscale { runningUpscales += 1 }
            if Self.isVideoCompress(job) { runningVideos += 1 }

            let keepsMetadata = settings.keepsMetadata
            let report: @Sendable (Double) -> Void = { [model] progress in
                Task { @MainActor in model.setProgress(job.id, to: progress) }
            }
            tasks[job.id] = Task {
                let state = await Self.process(job, keepsMetadata: keepsMetadata, report: report)
                tasks[job.id] = nil
                model.update(job.id, to: state)
                runningCount -= 1
                if job.mode == .upscale { runningUpscales -= 1 }
                if Self.isVideoCompress(job) { runningVideos -= 1 }
                startWaitingJobs()
            }
        }
    }

    @concurrent
    private nonisolated static func process(
        _ job: FileJob,
        keepsMetadata: Bool,
        report: @escaping @Sendable (Double) -> Void
    ) async -> JobState {
        do {
            switch job.mode {
            case .compress where job.isVideo:
                let result = try await VideoCompressor.compress(
                    job.url, preset: job.preset, keepsMetadata: keepsMetadata, progress: report
                )
                return state(for: result)
            case .compress:
                return try compress(job.url, preset: job.preset, keepsMetadata: keepsMetadata, format: job.outputFormat)
            case .upscale:
                var lastPercent = -1
                let result = try Upscaler.upscale(
                    job.url, scale: job.scale, keepsMetadata: keepsMetadata, format: job.outputFormat
                ) { fraction in
                    // Whole percents only, so the panel is not redrawn for every tile.
                    let percent = Int(fraction * 100)
                    guard percent != lastPercent else { return }
                    lastPercent = percent
                    report(fraction)
                }
                return .upscaled(output: result.output, byteCount: result.byteCount, width: result.width, height: result.height)
            }
        } catch is CancellationError {
            return .cancelled
        } catch let error as LocalizedError {
            return .failed(message: error.errorDescription ?? "Gagal memproses file")
        } catch {
            return .failed(message: "Gagal memproses file")
        }
    }

    private nonisolated static func compress(
        _ url: URL, preset: CompressionPreset, keepsMetadata: Bool, format: OutputFormat
    ) throws -> JobState {
        let isPDF = (try? url.resourceValues(forKeys: [.contentTypeKey]).contentType)?.conforms(to: .pdf) == true
        let result = isPDF
            ? try PDFCompressor.compress(url, preset: preset, keepsMetadata: keepsMetadata)
            : try ImageCompressor.compress(url, preset: preset, keepsMetadata: keepsMetadata, format: format)
        return state(for: result)
    }

    private nonisolated static func state(for result: CompressionResult) -> JobState {
        switch result {
        case .compressed(let output, let byteCount):
            return .compressed(output: output, byteCount: byteCount)
        case .alreadyOptimal:
            return .alreadyOptimal
        }
    }
}
