import AppKit
import SwiftUI

@MainActor
final class PanelController {
    static let panelSize = NSSize(width: 340, height: 460)
    private static let gapBelowMenuBar: CGFloat = 6
    private static let screenMargin: CGFloat = 8

    private let model = PanelModel()
    private let settings = AppSettings()
    private lazy var queue = JobQueue(model: model, settings: settings)
    private lazy var panel: FloatingPanel = makePanel()
    private var statusItemRect: NSRect = .zero
    private lazy var outsideClickMonitor = OutsideClickMonitor(
        ignoring: { [weak self] in self?.statusItemRect ?? .zero },
        onClick: { [weak self] in self?.close() }
    )
    private lazy var autoCloseTimer = AutoCloseTimer(
        duration: { [settings] in .seconds(settings.autoCloseSeconds) },
        shouldPause: { [weak self] in
            guard let self else { return false }
            return self.isPointerOverPanel || self.model.isProcessing
        },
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
        statusItemRect = anchor
        panel.setFrameOrigin(origin(below: anchor))
        panel.makeKeyAndOrderFront(nil)
        autoCloseTimer.start()
        outsideClickMonitor.start()
    }

    /// Opens the panel, if needed, and starts the files in the given mode.
    /// Used for files that arrive from outside the panel, such as Finder services.
    func open(_ urls: [URL], mode: ProcessingMode, below anchor: NSRect) {
        model.mode = mode
        if !panel.isVisible {
            show(below: anchor)
        }
        queue.add(urls)
        autoCloseTimer.reset()
    }

    func close() {
        outsideClickMonitor.stop()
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
        panel.onEscape = { [weak self] in self?.close() }

        let glass = NSGlassEffectView(frame: NSRect(origin: .zero, size: Self.panelSize))
        glass.cornerRadius = 24
        glass.autoresizingMask = [.width, .height]

        let rootView = PanelView(
            model: model,
            settings: settings,
            onDrop: { [weak self] urls in self?.queue.add(urls) ?? false },
            onCancel: { [weak self] id in self?.queue.cancel(id) },
            onQuit: { NSApp.terminate(nil) }
        )
        let hosting = NSHostingView(rootView: rootView)
        hosting.sizingOptions = []
        glass.contentView = hosting

        panel.contentView = glass
        return panel
    }
}
