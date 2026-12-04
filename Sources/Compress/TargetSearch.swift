import Foundation

/// Finds the best quality setting that still reaches a size target.
enum TargetSearch {
    /// `candidates` run from best quality to smallest output. Returns the first
    /// candidate whose output is at most `targetBytes`, or the last one when none
    /// is small enough. Output size is assumed to shrink along the list, so only
    /// about log2(n) candidates are actually encoded.
    static func first<Candidate, Output>(
        _ candidates: [Candidate],
        atMost targetBytes: Int64,
        encode: (Candidate) throws -> (output: Output, byteCount: Int64)
    ) throws -> Output {
        precondition(!candidates.isEmpty)
        var encoded: [Int: (output: Output, byteCount: Int64)] = [:]
        func result(at index: Int) throws -> (output: Output, byteCount: Int64) {
            if let cached = encoded[index] { return cached }
            let value = try encode(candidates[index])
            encoded[index] = value
            return value
        }

        var low = 0
        var high = candidates.count - 1
        var found: Int?
        while low <= high {
            let middle = (low + high) / 2
            if try result(at: middle).byteCount <= targetBytes {
                found = middle
                high = middle - 1
            } else {
                low = middle + 1
            }
        }
        return try result(at: found ?? candidates.count - 1).output
    }

    /// `count` evenly spaced qualities from the top of `range` down to the bottom.
    static func qualities(in range: ClosedRange<Double>, count: Int) -> [Double] {
        (0..<count).map { range.upperBound - (range.upperBound - range.lowerBound) * Double($0) / Double(count - 1) }
    }
}
