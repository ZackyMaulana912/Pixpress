import AppKit

/// Reports clicks in other apps. A left press only counts as a click once it is
/// released close to where it started, so starting a drag in Finder (to drop a
/// file on the panel) does not close the panel.
@MainActor
final class OutsideClickMonitor {
    nonisolated static let dragThreshold: CGFloat = 4

    private let ignoredRect: () -> NSRect
    private let onClick: () -> Void
    private var monitor: Any?
    private var pressLocation: NSPoint?

    init(ignoring ignoredRect: @escaping () -> NSRect, onClick: @escaping () -> Void) {
        self.ignoredRect = ignoredRect
        self.onClick = onClick
    }

    func start() {
        guard monitor == nil else { return }
        monitor = NSEvent.addGlobalMonitorForEvents(
            matching: [.leftMouseDown, .leftMouseUp, .rightMouseDown, .otherMouseDown]
        ) { [weak self] event in
            let type = event.type
            MainActor.assumeIsolated {
                self?.handle(type, at: NSEvent.mouseLocation)
            }
        }
    }

    func stop() {
        if let monitor {
            NSEvent.removeMonitor(monitor)
        }
        monitor = nil
        pressLocation = nil
    }

    func handle(_ type: NSEvent.EventType, at location: NSPoint) {
        // The status item click also arrives here and is left to its own toggle.
        if ignoredRect().contains(location) {
            pressLocation = nil
            return
        }
        switch type {
        case .leftMouseDown:
            pressLocation = location
        case .leftMouseUp:
            defer { pressLocation = nil }
            guard let start = pressLocation, Self.isClick(from: start, to: location) else { return }
            onClick()
        default:
            onClick()
        }
    }

    nonisolated static func isClick(from start: NSPoint, to end: NSPoint) -> Bool {
        hypot(end.x - start.x, end.y - start.y) <= dragThreshold
    }
}
