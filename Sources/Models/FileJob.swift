import Foundation

struct FileJob: Identifiable, Hashable, Sendable {
    let id = UUID()
    let url: URL
    let mode: ProcessingMode
    let byteCount: Int64?
    var state: JobState = .waiting

    var name: String { url.lastPathComponent }

    init(url: URL, mode: ProcessingMode) {
        self.url = url
        self.mode = mode
        let values = try? url.resourceValues(forKeys: [.fileSizeKey])
        self.byteCount = values?.fileSize.map(Int64.init)
    }
}
