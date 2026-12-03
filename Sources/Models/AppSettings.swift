import Foundation
import Observation

@MainActor
@Observable
final class AppSettings {
    static let autoCloseRange = 5...10
    static let defaultAutoCloseSeconds = 7

    private enum Key {
        static let autoCloseSeconds = "autoCloseSeconds"
        static let preset = "compressionPreset"
        static let keepsMetadata = "keepsMetadata"
    }

    @ObservationIgnored private let defaults: UserDefaults

    var autoCloseSeconds: Int {
        didSet {
            let clamped = Self.clamp(autoCloseSeconds)
            if clamped != autoCloseSeconds {
                autoCloseSeconds = clamped
                return
            }
            defaults.set(autoCloseSeconds, forKey: Key.autoCloseSeconds)
        }
    }

    var preset: CompressionPreset {
        didSet { defaults.set(preset.rawValue, forKey: Key.preset) }
    }

    /// EXIF, GPS and other metadata are removed unless this is on.
    var keepsMetadata: Bool {
        didSet { defaults.set(keepsMetadata, forKey: Key.keepsMetadata) }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let stored = defaults.object(forKey: Key.autoCloseSeconds) as? Int
        autoCloseSeconds = Self.clamp(stored ?? Self.defaultAutoCloseSeconds)
        preset = defaults.string(forKey: Key.preset).flatMap(CompressionPreset.init(rawValue:)) ?? .default
        keepsMetadata = defaults.bool(forKey: Key.keepsMetadata)
    }

    private static func clamp(_ value: Int) -> Int {
        min(max(value, autoCloseRange.lowerBound), autoCloseRange.upperBound)
    }
}
