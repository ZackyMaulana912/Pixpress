import Foundation

enum CompressionPreset: String, CaseIterable, Identifiable, Sendable {
    case light
    case balanced
    case maximum

    static let `default`: CompressionPreset = .balanced

    var id: String { rawValue }

    var title: String {
        switch self {
        case .light: "Ringan"
        case .balanced: "Seimbang"
        case .maximum: "Maksimal"
        }
    }

    /// Lossy quality for JPEG and HEIC output, from 0 (smallest) to 1 (best).
    var imageQuality: Double {
        switch self {
        case .light: 0.85
        case .balanced: 0.72
        case .maximum: 0.55
        }
    }
}
