import AppKit

/// Non-activating panel that can still become key, so it receives clicks and keys
/// without pulling focus away from the frontmost app.
final class FloatingPanel: NSPanel {
    private static let interactionEvents: Set<NSEvent.EventType> = [
        .leftMouseDown, .rightMouseDown, .otherMouseDown, .keyDown, .scrollWheel,
    ]

    private static let escapeKeyCode: UInt16 = 53

    var onInteraction: (() -> Void)?
    var onEscape: (() -> Void)?

    init(contentRect: NSRect) {
        super.init(
            contentRect: contentRect,
            styleMask: [.nonactivatingPanel, .borderless, .fullSizeContentView],
            backing: .buffered,
            defer: true
        )
        isFloatingPanel = true
        level = .statusBar
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        isMovable = false
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
    }

    override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown, event.keyCode == Self.escapeKeyCode, let onEscape {
            onEscape()
            return
        }
        if Self.interactionEvents.contains(event.type) {
            onInteraction?()
        }
        super.sendEvent(event)
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}
