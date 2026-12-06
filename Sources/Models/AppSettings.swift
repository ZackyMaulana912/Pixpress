import Foundation
import Observation

/// The subset of UserDefaults that settings need, so tests can use memory instead of disk.
protocol SettingsStore: AnyObject {
    func object(forKey defaultName: String) -> Any?
    func set(_ value: Any?, forKey defaultName: String)
}

extension UserDefaults: SettingsStore {}

@MainActor
@Observable
final class AppSettings {
    static let autoCloseRange = 5...10
    static let defaultAutoCloseSeconds = 7

    private enum Key {
        static let autoCloseSeconds = "autoCloseSeconds"
        static let preset = "compressionPreset"
        static let keepsMetadata = "keepsMetadata"
        static let upscaleScale = "upscaleScale"
        static let outputFormat = "outputFormat"
    }

    @ObservationIgnored private let defaults: any SettingsStore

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

    var upscaleScale: UpscaleScale {
        didSet { defaults.set(upscaleScale.rawValue, forKey: Key.upscaleScale) }
    }

    var outputFormat: OutputFormat {
        didSet { defaults.set(outputFormat.rawValue, forKey: Key.outputFormat) }
    }

    init(defaults: any SettingsStore = UserDefaults.standard) {
        self.defaults = defaults
        let stored = defaults.object(forKey: Key.autoCloseSeconds) as? Int
        autoCloseSeconds = Self.clamp(stored ?? Self.defaultAutoCloseSeconds)
        preset = (defaults.object(forKey: Key.preset) as? String).flatMap(CompressionPreset.init(rawValue:)) ?? .default
        keepsMetadata = defaults.object(forKey: Key.keepsMetadata) as? Bool ?? false
        upscaleScale = (defaults.object(forKey: Key.upscaleScale) as? Int).flatMap(UpscaleScale.init(rawValue:)) ?? .default
        outputFormat = (defaults.object(forKey: Key.outputFormat) as? String).flatMap(OutputFormat.init(rawValue:)) ?? .default
    }

    private static func clamp(_ value: Int) -> Int {
        min(max(value, autoCloseRange.lowerBound), autoCloseRange.upperBound)
    }
}
