import Foundation

struct FileJob: Identifiable, Hashable, Sendable {
    let id = UUID()
    let url: URL
    let byteCount: Int64?

    var name: String { url.lastPathComponent }

    init(url: URL) {
        self.url = url
        let values = try? url.resourceValues(forKeys: [.fileSizeKey])
        self.byteCount = values?.fileSize.map(Int64.init)
    }
}
