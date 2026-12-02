import Foundation

enum ProcessingMode: String, CaseIterable, Identifiable, Sendable {
    case compress
    case upscale

    var id: String { rawValue }

    var title: String {
        switch self {
        case .compress: "Compress"
        case .upscale: "Upscale"
        }
    }

    var symbolName: String {
        switch self {
        case .compress: "arrow.down.right.and.arrow.up.left"
        case .upscale: "arrow.up.left.and.arrow.down.right"
        }
    }
}
