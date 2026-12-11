import Foundation

/// Passes progress on only when it reaches a new whole percent, so the panel
/// is not redrawn for every tile or frame. Never goes backwards.
struct WholePercentProgress {
    private var lastPercent = -1

    /// The fraction rounded down to a whole percent, or nil when that percent was already reported.
    mutating func step(_ fraction: Double) -> Double? {
        let percent = min(max(Int(fraction * 100), 0), 100)
        guard percent > lastPercent else { return nil }
        lastPercent = percent
        return Double(percent) / 100
    }
}
