import Foundation
import Testing
@testable import Pixpress

private final class MemoryStore: SettingsStore {
    var values: [String: Any] = [:]
    func object(forKey defaultName: String) -> Any? { values[defaultName] }
    func set(_ value: Any?, forKey defaultName: String) { values[defaultName] = value }
}

@MainActor
struct AppSettingsTests {
    @Test func defaultsMatchSpec() {
        let settings = AppSettings(defaults: MemoryStore())
        #expect(settings.autoCloseSeconds == 7)
        #expect(settings.preset == .balanced)
        #expect(settings.keepsMetadata == false)
    }

    @Test func autoCloseIsClampedToRange() {
        let store = MemoryStore()
        store.values["autoCloseSeconds"] = 99
        #expect(AppSettings(defaults: store).autoCloseSeconds == 10)

        let settings = AppSettings(defaults: store)
        settings.autoCloseSeconds = 1
        #expect(settings.autoCloseSeconds == 5)
        #expect(store.values["autoCloseSeconds"] as? Int == 5)
    }

    @Test func valuesPersist() {
        let store = MemoryStore()
        let settings = AppSettings(defaults: store)
        settings.preset = .maximum
        settings.keepsMetadata = true
        let reloaded = AppSettings(defaults: store)
        #expect(reloaded.preset == .maximum)
        #expect(reloaded.keepsMetadata == true)
    }
}
