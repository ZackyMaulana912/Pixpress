import AppKit
import Testing
@testable import Pixpress

@MainActor
struct ServiceProviderTests {
    private func pasteboard(with urls: [URL]) -> NSPasteboard {
        let pasteboard = NSPasteboard.withUniqueName()
        pasteboard.clearContents()
        pasteboard.writeObjects(urls.map { $0 as NSURL })
        return pasteboard
    }

    @Test func compressServiceHandsFilesOver() {
        var received: [([URL], ProcessingMode)] = []
        let provider = ServiceProvider { received.append(($0, $1)) }
        let photo = URL(fileURLWithPath: "/tmp/foto.jpg")
        let board = pasteboard(with: [photo])
        defer { board.releaseGlobally() }
        var error: NSString?

        provider.compressFiles(board, userData: nil, error: &error)

        #expect(error == nil)
        #expect(received.count == 1)
        #expect(received.first?.0 == [photo])
        #expect(received.first?.1 == .compress)
    }

    @Test func upscaleServiceHandsFilesOver() {
        var received: [([URL], ProcessingMode)] = []
        let provider = ServiceProvider { received.append(($0, $1)) }
        let photos = [URL(fileURLWithPath: "/tmp/kecil.png"), URL(fileURLWithPath: "/tmp/pantai.jpg")]
        let board = pasteboard(with: photos)
        defer { board.releaseGlobally() }
        var error: NSString?

        provider.upscaleFiles(board, userData: nil, error: &error)

        #expect(error == nil)
        #expect(received.first?.0 == photos)
        #expect(received.first?.1 == .upscale)
    }

    @Test func reportsAnErrorWhenNoFilesArrive() {
        var calls = 0
        let provider = ServiceProvider { _, _ in calls += 1 }
        let board = pasteboard(with: [])
        defer { board.releaseGlobally() }
        var error: NSString?

        provider.compressFiles(board, userData: nil, error: &error)

        #expect(calls == 0)
        #expect(error == "Tidak ada file yang bisa diproses")
    }
}
