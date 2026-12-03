import AppKit
import SwiftUI

@MainActor
final class PanelController {
    static let panelSize = NSSize(width: 340, height: 460)
    private static let gapBelowMenuBar: CGFloat = 6
    private static let screenMargin: CGFloat = 8

    private let model = PanelModel()
    private let settings = AppSettings()
    private lazy var panel: FloatingPanel = makePanel()
    private lazy var autoCloseTimer = AutoCloseTimer(
        duration: { [settings] in .seconds(settings.autoCloseSeconds) },
        shouldPause: { [weak self] in self?.isPointerOverPanel ?? false },
        onTimeout: { [weak self] in self?.close() }
    )

    var isVisible: Bool { panel.isVisible }

    /// Polled rather than tracked with NSTrackingArea, because the pointer
    /// location stays current during drag sessions started in other apps.
    private var isPointerOverPanel: Bool {
        panel.isVisible && panel.frame.contains(NSEvent.mouseLocation)
    }

    func toggle(below anchor: NSRect) {
        if panel.isVisible {
            close()
        } else {
            show(below: anchor)
        }
    }

    func show(below anchor: NSRect) {
        panel.setFrameOrigin(origin(below: anchor))
        panel.makeKeyAndOrderFront(nil)
        autoCloseTimer.start()
    }

    func close() {
        autoCloseTimer.stop()
        panel.orderOut(nil)
    }

    private func origin(below anchor: NSRect) -> NSPoint {
        let size = Self.panelSize
        var x = anchor.midX - size.width / 2
        let y = anchor.minY - size.height - Self.gapBelowMenuBar

        let screen = NSScreen.screens.first { $0.frame.intersects(anchor) } ?? NSScreen.main
        if let visible = screen?.visibleFrame {
            x = min(max(x, visible.minX + Self.screenMargin), visible.maxX - size.width - Self.screenMargin)
        }
        return NSPoint(x: x, y: y)
    }

    private func makePanel() -> FloatingPanel {
        let panel = FloatingPanel(contentRect: NSRect(origin: .zero, size: Self.panelSize))
        panel.onInteraction = { [weak self] in self?.autoCloseTimer.reset() }

        let glass = NSGlassEffectView(frame: NSRect(origin: .zero, size: Self.panelSize))
        glass.cornerRadius = 24
        glass.autoresizingMask = [.width, .height]

        let rootView = PanelView(model: model) { NSApp.terminate(nil) }
        let hosting = NSHostingView(rootView: rootView)
        hosting.sizingOptions = []
        glass.contentView = hosting

        panel.contentView = glass
        return panel
    }
}
