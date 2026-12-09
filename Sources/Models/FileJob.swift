import Foundation
import UniformTypeIdentifiers

struct FileJob: Identifiable, Hashable, Sendable {
    let id = UUID()
    let url: URL
    let mode: ProcessingMode
    /// Taken when the file is dropped, so changing the setting later does not affect it.
    let preset: CompressionPreset
    let scale: UpscaleScale
    let outputFormat: OutputFormat
    let byteCount: Int64?
    let isVideo: Bool
    var state: JobState = .waiting
    /// From 0 to 1 while processing, for jobs that can report it.
    var progress: Double?

    var name: String { url.lastPathComponent }

    init(
        url: URL,
        mode: ProcessingMode,
        preset: CompressionPreset = .default,
        scale: UpscaleScale = .default,
        outputFormat: OutputFormat = .default
    ) {
        self.url = url
        self.mode = mode
        self.preset = preset
        self.scale = scale
        self.outputFormat = outputFormat
        let values = try? url.resourceValues(forKeys: [.fileSizeKey, .contentTypeKey])
        self.byteCount = values?.fileSize.map(Int64.init)
        self.isVideo = values?.contentType?.conforms(to: .movie) == true
    }
}
