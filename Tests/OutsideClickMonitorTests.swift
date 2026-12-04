import AppKit
import Testing
@testable import Pixpress

@MainActor
struct OutsideClickMonitorTests {
    private final class Counter {
        var clicks = 0
    }

    private func makeMonitor(_ counter: Counter) -> OutsideClickMonitor {
        OutsideClickMonitor(
            ignoring: { NSRect(x: 1000, y: 1000, width: 24, height: 24) },
            onClick: { counter.clicks += 1 }
        )
    }

    @Test func pressAndReleaseInPlaceIsAClick() {
        let counter = Counter()
        let monitor = makeMonitor(counter)
        monitor.handle(.leftMouseDown, at: NSPoint(x: 100, y: 100))
        monitor.handle(.leftMouseUp, at: NSPoint(x: 102, y: 101))
        #expect(counter.clicks == 1)
    }

    @Test func pressThatMovesIsADragAndKeepsThePanelOpen() {
        let counter = Counter()
        let monitor = makeMonitor(counter)
        monitor.handle(.leftMouseDown, at: NSPoint(x: 100, y: 100))
        #expect(counter.clicks == 0)
        monitor.handle(.leftMouseUp, at: NSPoint(x: 400, y: 300))
        #expect(counter.clicks == 0)
    }

    @Test func statusItemClicksAreIgnored() {
        let counter = Counter()
        let monitor = makeMonitor(counter)
        monitor.handle(.leftMouseDown, at: NSPoint(x: 1010, y: 1010))
        monitor.handle(.leftMouseUp, at: NSPoint(x: 1010, y: 1010))
        monitor.handle(.rightMouseDown, at: NSPoint(x: 1010, y: 1010))
        #expect(counter.clicks == 0)
    }

    @Test func rightClickClosesImmediately() {
        let counter = Counter()
        let monitor = makeMonitor(counter)
        monitor.handle(.rightMouseDown, at: NSPoint(x: 100, y: 100))
        #expect(counter.clicks == 1)
    }

    @Test func releaseWithoutPressIsIgnored() {
        let counter = Counter()
        let monitor = makeMonitor(counter)
        monitor.handle(.leftMouseUp, at: NSPoint(x: 100, y: 100))
        #expect(counter.clicks == 0)
    }
}
