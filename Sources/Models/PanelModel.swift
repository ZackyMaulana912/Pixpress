import Foundation
import Observation

@MainActor
@Observable
final class PanelModel {
    var mode: ProcessingMode = .compress
    private(set) var jobs: [FileJob] = []

    /// Adds regular files, skipping folders and files already in the list.
    /// Returns true when at least one file was added.
    @discardableResult
    func add(_ urls: [URL]) -> Bool {
        let existing = Set(jobs.map(\.url))
        let newJobs = urls
            .filter { $0.isFileURL && !existing.contains($0) }
            .filter { (try? $0.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true }
            .map { FileJob(url: $0, mode: mode) }
        jobs.append(contentsOf: newJobs)
        return !newJobs.isEmpty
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
    }

    func remove(_ job: FileJob) {
        jobs.removeAll { $0.id == job.id }
    }

    func clear() {
        jobs.removeAll()
    }
}
