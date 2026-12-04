import Foundation

/// Splits one image axis into fixed size tiles that overlap their neighbours.
/// Each tile owns a `core` range; cores never overlap and together cover the
/// whole axis, so seams fall where every tile still had context on both sides.
enum TileLayout {
    struct Span: Equatable {
        /// Where the tile starts. The tile always spans `start..<start + size`.
        let start: Int
        /// The part of the axis this tile's output is used for.
        let core: Range<Int>
    }

    /// `length` must be at least `size`; smaller images are padded first.
    static func spans(length: Int, size: Int, overlap: Int) -> [Span] {
        precondition(length >= size && size > 2 * overlap && overlap >= 0)
        let step = size - 2 * overlap
        let count = (length + step - 1) / step
        return (0..<count).map { index in
            let coreStart = index * step
            let coreEnd = min(coreStart + step, length)
            let start = min(max(coreStart - overlap, 0), length - size)
            return Span(start: start, core: coreStart..<coreEnd)
        }
    }
}
