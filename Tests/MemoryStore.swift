import Foundation
@testable import Pixpress

/// Settings storage that lives in memory only, so tests never touch disk.
final class MemoryStore: SettingsStore {
    var values: [String: Any] = [:]
    func object(forKey defaultName: String) -> Any? { values[defaultName] }
    func set(_ value: Any?, forKey defaultName: String) { values[defaultName] = value }
}
