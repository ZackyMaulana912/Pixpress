import Foundation
import Observation

@MainActor
@Observable
final class PanelModel {
    var mode: ProcessingMode = .compress
    private(set) var jobs: [FileJob] = []

    /// Adds regular files, skipping folders and files that are still pending.
    /// A file dropped again after it finished replaces its old row.
    /// Returns true when at least one file was added.
    @discardableResult
    func add(
        _ urls: [URL],
        preset: CompressionPreset = .default,
        scale: UpscaleScale = .default,
        outputFormat: OutputFormat = .default
    ) -> Bool {
        let pending = Set(jobs.filter(\.state.isPending).map(\.url))
        let newJobs = urls
            .filter { $0.isFileURL && !pending.contains($0) }
            .filter { (try? $0.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true }
            .map { FileJob(url: $0, mode: mode, preset: preset, scale: scale, outputFormat: outputFormat) }
        let replaced = Set(newJobs.map(\.url))
        jobs.removeAll { replaced.contains($0.url) }
        jobs.append(contentsOf: newJobs)
        return !newJobs.isEmpty
    }

    var hasFinishedJobs: Bool {
        jobs.contains { !$0.state.isPending }
    }

    var isProcessing: Bool {
        jobs.contains { $0.state.isPending }
    }

    func job(withID id: FileJob.ID) -> FileJob? {
        jobs.first { $0.id == id }
    }

    func update(_ id: FileJob.ID, to state: JobState) {
        guard let index = jobs.firstIndex(where: { $0.id == id }) else { return }
        jobs[index].state = state
        jobs[index].progress = nil
    }

    /// Ignored once the job has finished, since progress reports can arrive late.
    func setProgress(_ id: FileJob.ID, to progress: Double) {
        guard let index = jobs.firstIndex(where: { $0.id == id }), jobs[index].state == .processing else { return }
        jobs[index].progress = progress
    }

    func remove(_ job: FileJob) {
        jobs.removeAll { $0.id == job.id }
    }

    /// Removes finished rows only; pending jobs keep running.
    func clearFinished() {
        jobs.removeAll { !$0.state.isPending }
    }
}
