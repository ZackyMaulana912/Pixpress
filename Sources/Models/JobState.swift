import Foundation

enum JobState: Hashable, Sendable {
    case waiting
    case processing
    case compressed(output: URL, byteCount: Int64)
    /// The result was not smaller than the original, so it was discarded.
    case alreadyOptimal
    case failed(message: String)

    var isPending: Bool {
        switch self {
        case .waiting, .processing: true
        case .compressed, .alreadyOptimal, .failed: false
        }
    }
}
