import Foundation

enum JobState: Hashable, Sendable {
    case waiting
    case processing
    case compressed(output: URL, byteCount: Int64)
    /// The result was not smaller than the original, so it was discarded.
    case alreadyOptimal
    case upscaled(output: URL, byteCount: Int64, width: Int, height: Int)
    case failed(message: String)
    /// Stopped by the user before it finished. Nothing was written.
    case cancelled

    var isPending: Bool {
        switch self {
        case .waiting, .processing: true
        case .compressed, .alreadyOptimal, .upscaled, .failed, .cancelled: false
        }
    }

    /// The file Pixpress wrote, if any.
    var output: URL? {
        switch self {
        case .compressed(let output, _), .upscaled(let output, _, _, _): output
        case .waiting, .processing, .alreadyOptimal, .failed, .cancelled: nil
        }
    }
}
