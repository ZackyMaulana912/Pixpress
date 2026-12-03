import Foundation
import Observation

@MainActor
@Observable
final class AppSettings {
    static let autoCloseRange = 5...10
    static let defaultAutoCloseSeconds = 7

    private enum Key {
        static let autoCloseSeconds = "autoCloseSeconds"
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

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let stored = defaults.object(forKey: Key.autoCloseSeconds) as? Int
        autoCloseSeconds = Self.clamp(stored ?? Self.defaultAutoCloseSeconds)
    }

    private static func clamp(_ value: Int) -> Int {
        min(max(value, autoCloseRange.lowerBound), autoCloseRange.upperBound)
    }
}
