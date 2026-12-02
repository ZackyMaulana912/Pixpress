import AppKit
import SwiftUI

@MainActor
final class PanelController {
    static let panelSize = NSSize(width: 340, height: 460)
    private static let gapBelowMenuBar: CGFloat = 6
    private static let screenMargin: CGFloat = 8

    private let model = PanelModel()
    private lazy var panel: FloatingPanel = makePanel()

    var isVisible: Bool { panel.isVisible }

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
    }

    func close() {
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
