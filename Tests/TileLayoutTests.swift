import Testing
@testable import Pixpress

struct TileLayoutTests {
    @Test(arguments: [256, 257, 300, 480, 481, 1000, 4096])
    func coresCoverTheAxisExactlyOnceAndStayInsideTheirTile(length: Int) {
        let spans = TileLayout.spans(length: length, size: 256, overlap: 16)
        var next = 0
        for span in spans {
            #expect(span.core.lowerBound == next)
            #expect(span.start >= 0 && span.start + 256 <= length)
            #expect(span.core.lowerBound >= span.start && span.core.upperBound <= span.start + 256)
            next = span.core.upperBound
        }
        #expect(next == length)
    }

    @Test func innerSeamsHaveContextOnBothSides() {
        let spans = TileLayout.spans(length: 1000, size: 256, overlap: 16)
        for span in spans.dropFirst().dropLast() {
            #expect(span.core.lowerBound - span.start >= 16)
            #expect(span.start + 256 - span.core.upperBound >= 16)
        }
    }
}
