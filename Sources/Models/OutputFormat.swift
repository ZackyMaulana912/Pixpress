import Foundation

/// The image format results are saved in. Automatic keeps JPEG and HEIC as
/// they are and turns PNG without transparency and WebP into JPEG.
enum OutputFormat: String, CaseIterable, Identifiable, Sendable {
    case automatic
    case jpeg
    case heic

    static let `default`: OutputFormat = .automatic

    var id: String { rawValue }

    var title: String {
        switch self {
        case .automatic: "Otomatis"
        case .jpeg: "JPEG"
        case .heic: "HEIC"
        }
    }
}
