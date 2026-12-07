import AppKit
import Testing
@testable import Pixpress

struct PasteboardFilesTests {
    @Test func readsFileURLsAndSkipsWebLinks() {
        let pasteboard = NSPasteboard.withUniqueName()
        defer { pasteboard.releaseGlobally() }
        let photo = URL(fileURLWithPath: "/tmp/foto.jpg")
        let report = URL(fileURLWithPath: "/tmp/laporan.pdf")
        pasteboard.clearContents()
        pasteboard.writeObjects([photo as NSURL, URL(string: "https://example.com")! as NSURL, report as NSURL])

        #expect(PasteboardFiles.urls(from: pasteboard) == [photo, report])
    }

    @Test func emptyPasteboardGivesNoFiles() {
        let pasteboard = NSPasteboard.withUniqueName()
        defer { pasteboard.releaseGlobally() }
        pasteboard.clearContents()

        #expect(PasteboardFiles.urls(from: pasteboard).isEmpty)
    }
}
