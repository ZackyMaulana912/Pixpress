import Foundation
import Testing
@testable import Pixpress

@MainActor
struct AppSettingsTests {
    @Test func defaultsMatchSpec() {
        let settings = AppSettings(defaults: MemoryStore())
        #expect(settings.autoCloseSeconds == 7)
        #expect(settings.preset == .balanced)
        #expect(settings.keepsMetadata == false)
        #expect(settings.outputFormat == .automatic)
    }

    @Test func unknownOutputFormatFallsBackToAutomatic() {
        let store = MemoryStore()
        store.values["outputFormat"] = "gif"
        #expect(AppSettings(defaults: store).outputFormat == .automatic)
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
        settings.outputFormat = .heic
        let reloaded = AppSettings(defaults: store)
        #expect(reloaded.preset == .maximum)
        #expect(reloaded.keepsMetadata == true)
        #expect(reloaded.outputFormat == .heic)
    }
}
