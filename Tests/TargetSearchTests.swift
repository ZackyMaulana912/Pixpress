import Testing
@testable import Pixpress

struct TargetSearchTests {
    private let sizes: [Int64] = [100, 90, 80, 70, 60, 50, 40, 30]

    @Test func picksTheBestCandidateThatFits() throws {
        var encoded: [Int] = []
        let index = try TargetSearch.first(Array(sizes.indices), atMost: 65) { index in
            encoded.append(index)
            return (index, sizes[index])
        }
        #expect(index == 4)
        #expect(encoded.count <= 4)
    }

    @Test func usesTheSmallestWhenNothingFits() throws {
        let index = try TargetSearch.first(Array(sizes.indices), atMost: 10) { ($0, sizes[$0]) }
        #expect(index == sizes.count - 1)
    }

    @Test func usesTheBestWhenEverythingFits() throws {
        let index = try TargetSearch.first(Array(sizes.indices), atMost: 1000) { ($0, sizes[$0]) }
        #expect(index == 0)
    }

    @Test func qualitiesRunFromTopToBottom() {
        let qualities = TargetSearch.qualities(in: 0.5...0.85, count: 8)
        #expect(qualities.first == 0.85)
        #expect(abs(qualities.last! - 0.5) < 0.0001)
        #expect(qualities == qualities.sorted(by: >))
    }
}
