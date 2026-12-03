import Foundation
import UniformTypeIdentifiers

/// Runs waiting jobs in the background, at most `maxConcurrent` at a time.
/// Each job reports its own outcome, so one failure never stops the others.
@MainActor
final class CompressQueue {
    static let maxConcurrent = 2

    private let model: PanelModel
    private let settings: AppSettings
    private var runningCount = 0

    init(model: PanelModel, settings: AppSettings) {
        self.model = model
        self.settings = settings
    }

    @discardableResult
    func add(_ urls: [URL]) -> Bool {
        let added = model.add(urls)
        if added { startWaitingJobs() }
        return added
    }

    private func startWaitingJobs() {
        while runningCount < Self.maxConcurrent,
              let job = model.jobs.first(where: { $0.state == .waiting }) {
            model.update(job.id, to: .processing)
            runningCount += 1

            let preset = settings.preset
            let keepsMetadata = settings.keepsMetadata
            Task {
                let state = await Self.process(job.url, mode: job.mode, preset: preset, keepsMetadata: keepsMetadata)
                model.update(job.id, to: state)
                runningCount -= 1
                startWaitingJobs()
            }
        }
    }

    @concurrent
    private nonisolated static func process(
        _ url: URL,
        mode: ProcessingMode,
        preset: CompressionPreset,
        keepsMetadata: Bool
    ) async -> JobState {
        guard mode == .compress else { return .failed(message: "Upscale belum tersedia") }
        do {
            let isPDF = (try? url.resourceValues(forKeys: [.contentTypeKey]).contentType)?.conforms(to: .pdf) == true
            let result = isPDF
                ? try PDFCompressor.compress(url, preset: preset, keepsMetadata: keepsMetadata)
                : try ImageCompressor.compress(url, preset: preset, keepsMetadata: keepsMetadata)
            switch result {
            case .compressed(let output, let byteCount):
                return .compressed(output: output, byteCount: byteCount)
            case .alreadyOptimal:
                return .alreadyOptimal
            }
        } catch let error as CompressionError {
            return .failed(message: error.errorDescription ?? "Gagal memproses file")
        } catch {
            return .failed(message: "Gagal memproses file")
        }
    }
}
