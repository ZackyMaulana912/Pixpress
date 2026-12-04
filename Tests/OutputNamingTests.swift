import Foundation
import Testing
@testable import Pixpress

struct OutputNamingTests {
    @Test func candidateNamesUseSuffixAndCounter() {
        let input = URL(fileURLWithPath: "/tmp/folder/photo.JPG")
        #expect(OutputNaming.candidate(for: input, pathExtension: "JPG", index: 1).lastPathComponent == "photo-pixpress.JPG")
        #expect(OutputNaming.candidate(for: input, pathExtension: "jpg", index: 2).lastPathComponent == "photo-pixpress-2.jpg")
        #expect(OutputNaming.candidate(for: input, pathExtension: "jpg", index: 2).deletingLastPathComponent().path == "/tmp/folder")
    }

    @Test func placeNeverReplacesExistingFiles() throws {
        let files = try TestFiles()
        defer { files.remove() }
        let input = files.url("photo.jpg")
        try Data("original".utf8).write(to: input)
        try Data("older result".utf8).write(to: files.url("photo-pixpress.jpg"))

        let temporary = files.url("temp.jpg")
        try Data("new result".utf8).write(to: temporary)
        let placed = try OutputNaming.place(temporary, nextTo: input, pathExtension: "jpg")

        #expect(placed.lastPathComponent == "photo-pixpress-2.jpg")
        #expect(try String(contentsOf: input, encoding: .utf8) == "original")
        #expect(try String(contentsOf: files.url("photo-pixpress.jpg"), encoding: .utf8) == "older result")
        #expect(try String(contentsOf: placed, encoding: .utf8) == "new result")
        #expect(!FileManager.default.fileExists(atPath: temporary.path))
    }
}
