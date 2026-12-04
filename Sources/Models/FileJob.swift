import Foundation

struct FileJob: Identifiable, Hashable, Sendable {
    let id = UUID()
    let url: URL
    let mode: ProcessingMode
    /// Taken when the file is dropped, so changing the setting later does not affect it.
    let preset: CompressionPreset
    let scale: UpscaleScale
    let byteCount: Int64?
    var state: JobState = .waiting
    /// From 0 to 1 while processing, for jobs that can report it.
    var progress: Double?

    var name: String { url.lastPathComponent }

    init(url: URL, mode: ProcessingMode, preset: CompressionPreset = .default, scale: UpscaleScale = .default) {
        self.url = url
        self.mode = mode
        self.preset = preset
        self.scale = scale
        let values = try? url.resourceValues(forKeys: [.fileSizeKey])
        self.byteCount = values?.fileSize.map(Int64.init)
    }
}
