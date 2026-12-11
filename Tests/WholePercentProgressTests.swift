import Testing
@testable import Pixpress

struct WholePercentProgressTests {
    @Test func reportsEachWholePercentOnce() {
        var progress = WholePercentProgress()
        #expect(progress.step(0.001) == 0)
        #expect(progress.step(0.004) == nil)
        #expect(progress.step(0.426) == 0.42)
        #expect(progress.step(0.429) == nil)
        #expect(progress.step(1) == 1)
    }

    @Test func neverGoesBackwardsOrPastTheEnd() {
        var progress = WholePercentProgress()
        #expect(progress.step(0.5) == 0.5)
        #expect(progress.step(0.3) == nil)
        #expect(progress.step(1.2) == 1)
        #expect(progress.step(1.5) == nil)
    }
}
