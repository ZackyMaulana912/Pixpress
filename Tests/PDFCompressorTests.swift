import AppKit
import CoreGraphics
import CoreText
import Foundation
import PDFKit
import Testing
@testable import Pixpress

struct PDFCompressorTests {
    private static let marker = "Baris teks penanda Pixpress"

    /// Page 1: text and a large photo. Page 2: text only.
    private func makePDF(in files: TestFiles, name: String = "doc.pdf", withImage: Bool = true) -> URL {
        let url = files.url(name)
        var box = CGRect(x: 0, y: 0, width: 595, height: 842)
        let context = CGContext(url as CFURL, mediaBox: &box, nil)!
        let line = CTLineCreateWithAttributedString(
            NSAttributedString(string: Self.marker, attributes: [.font: NSFont.systemFont(ofSize: 14)])
        )
        context.beginPDFPage(nil)
        context.textPosition = CGPoint(x: 40, y: 800)
        CTLineDraw(line, context)
        if withImage {
            context.draw(TestFiles.makeImage(width: 3000, height: 2250), in: CGRect(x: 40, y: 300, width: 515, height: 386))
        }
        context.endPDFPage()
        context.beginPDFPage(nil)
        context.textPosition = CGPoint(x: 40, y: 800)
        CTLineDraw(line, context)
        context.endPDFPage()
        context.closePDF()
        return url
    }

    @Test func imagesAreRecompressedAndTextStaysText() throws {
        let files = try TestFiles()
        defer { files.remove() }
        let input = makePDF(in: files)

        guard case .compressed(let output, let byteCount) = try PDFCompressor.compress(input, preset: .balanced, keepsMetadata: false) else {
            Issue.record("expected a compressed result")
            return
        }
        #expect(output.lastPathComponent == "doc-pixpress.pdf")
        #expect(byteCount < TestFiles.byteCount(of: input) / 2)
        let document = try #require(PDFDocument(url: output))
        #expect(document.pageCount == 2)
        #expect(document.page(at: 0)?.string?.contains(Self.marker) == true)
        #expect(document.page(at: 1)?.string?.contains(Self.marker) == true)
    }

    @Test func textOnlyPDFIsAlreadyOptimal() throws {
        let files = try TestFiles()
        defer { files.remove() }
        let input = makePDF(in: files, withImage: false)

        #expect(try PDFCompressor.compress(input, preset: .maximum, keepsMetadata: false) == .alreadyOptimal)
        #expect(files.contents() == ["doc.pdf"])
    }

    @Test func authorIsRemovedButTitleKept() throws {
        let files = try TestFiles()
        defer { files.remove() }
        let source = try #require(PDFDocument(url: makePDF(in: files, name: "raw.pdf")))
        source.documentAttributes = [
            PDFDocumentAttribute.titleAttribute: "Judul",
            PDFDocumentAttribute.authorAttribute: "Penulis",
        ]
        let input = files.url("meta.pdf")
        #expect(source.write(to: input))

        guard case .compressed(let output, _) = try PDFCompressor.compress(input, preset: .balanced, keepsMetadata: false) else {
            Issue.record("expected a compressed result")
            return
        }
        let attributes = try #require(PDFDocument(url: output)?.documentAttributes)
        #expect(attributes[PDFDocumentAttribute.titleAttribute] as? String == "Judul")
        #expect(attributes[PDFDocumentAttribute.authorAttribute] == nil)
    }

    @Test func passwordProtectedPDFIsRejected() throws {
        let files = try TestFiles()
        defer { files.remove() }
        let source = try #require(PDFDocument(url: makePDF(in: files, name: "raw.pdf")))
        let input = files.url("locked.pdf")
        #expect(source.write(to: input, withOptions: [.userPasswordOption: "abc", .ownerPasswordOption: "def"]))

        #expect(throws: CompressionError.protectedPDF) {
            try PDFCompressor.compress(input, preset: .balanced, keepsMetadata: false)
        }
        #expect(!files.contents().contains { $0.contains("pixpress") })
    }

    @Test func presetsGiveDifferentSizesAndLightReachesItsTarget() throws {
        let files = try TestFiles()
        defer { files.remove() }
        let input = makePDF(in: files)
        let original = Double(TestFiles.byteCount(of: input))
        var sizes: [Int64] = []
        for preset in CompressionPreset.allCases {
            guard case .compressed(_, let byteCount) = try PDFCompressor.compress(input, preset: preset, keepsMetadata: false) else {
                Issue.record("expected a compressed result for \(preset)")
                return
            }
            sizes.append(byteCount)
        }
        #expect(1 - Double(sizes[0]) / original >= CompressionPreset.light.targetReduction)
        #expect(sizes[0] > sizes[1] && sizes[1] > sizes[2])
    }
}
