import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItemController: StatusItemController?
    private var serviceProvider: ServiceProvider?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let controller = StatusItemController()
        statusItemController = controller

        let provider = ServiceProvider { [weak controller] urls, mode in
            controller?.openPanel(with: urls, mode: mode)
        }
        serviceProvider = provider
        NSApp.servicesProvider = provider
        // Picks up changes to the Services menu without logging out.
        NSUpdateDynamicServices()
    }
}
