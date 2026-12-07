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

    func openPanel(with urls: [URL], mode: ProcessingMode) {
        panelController.open(urls, mode: mode, below: iconAnchor())
    }

    /// The icon's frame on screen. When the icon is hidden, for example behind
    /// the notch on a crowded menu bar, the panel goes to the top right instead.
    private func iconAnchor() -> NSRect {
        if let button = statusItem.button, let window = button.window, window.isVisible {
            let frame = window.convertToScreen(button.convert(button.bounds, to: nil))
            if NSScreen.screens.contains(where: { $0.frame.intersects(frame) }) {
                return frame
            }
        }
        let visible = NSScreen.main?.visibleFrame ?? .zero
        return NSRect(x: visible.maxX - 1, y: visible.maxY, width: 1, height: 1)
    }
}
