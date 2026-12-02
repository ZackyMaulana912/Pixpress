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
            .map(FileJob.init(url:))
        jobs.append(contentsOf: newJobs)
        return !newJobs.isEmpty
    }

    func remove(_ job: FileJob) {
        jobs.removeAll { $0.id == job.id }
    }

    func clear() {
        jobs.removeAll()
    }
}
