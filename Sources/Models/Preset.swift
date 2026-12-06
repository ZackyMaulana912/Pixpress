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

    /// How much smaller the result should be, as a fraction of the original.
    /// Used when the format stays the same (JPEG, HEIC, PDF).
    var targetReduction: Double {
        switch self {
        case .light: 0.25
        case .balanced: 0.45
        case .maximum: 0.75
        }
    }

    /// Lossy quality the search may use, from 0 (smallest) to 1 (best). The lower
    /// bound keeps results presentable when a file cannot reach the target; the
    /// upper bound keeps presets apart when every quality would reach it.
    var qualityRange: ClosedRange<Double> {
        switch self {
        case .light: 0.70...1.0
        case .balanced: 0.50...0.85
        case .maximum: 0.30...0.65
        }
    }

    /// Quality for images that change format (PNG and WebP to JPEG). The format
    /// change alone saves far more than any target, so no search is needed.
    var conversionQuality: Double {
        switch self {
        case .light: 0.90
        case .balanced: 0.80
        case .maximum: 0.60
        }
    }

    var summary: String {
        "Ukuran file sekitar \(Int(targetReduction * 100))% lebih kecil"
    }
}
