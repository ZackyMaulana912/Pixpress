import Foundation
import Observation
import ServiceManagement

/// Opening at login is stored by macOS itself, so the status is read from
/// the system instead of being kept in UserDefaults.
@MainActor
@Observable
final class LaunchAtLogin {
    private(set) var isEnabled = false
    private(set) var message: String?

    init() {
        refresh()
    }

    func refresh() {
        let status = SMAppService.mainApp.status
        isEnabled = status == .enabled
        if status == .requiresApproval {
            message = "Izinkan Pixpress di Pengaturan Sistem > Umum > Item Login."
        }
    }

    func setEnabled(_ enabled: Bool) {
        message = nil
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            message = "Gagal mengubah: \(error.localizedDescription)"
        }
        refresh()
    }
}
