import AppKit

@MainActor
final class StatusItemController: NSObject {
    private let statusItem: NSStatusItem
    private let panelController = PanelController()

    override init() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        super.init()

        guard let button = statusItem.button else { return }
        let image = NSImage(
            systemSymbolName: "arrow.down.right.and.arrow.up.left",
            accessibilityDescription: "Pixpress"
        )
        image?.isTemplate = true
        button.image = image
        button.target = self
        button.action = #selector(togglePanel(_:))
    }

    @objc private func togglePanel(_ sender: NSStatusBarButton) {
        guard let buttonWindow = sender.window else { return }
        let anchor = buttonWindow.convertToScreen(sender.convert(sender.bounds, to: nil))
        panelController.toggle(below: anchor)
    }
}
