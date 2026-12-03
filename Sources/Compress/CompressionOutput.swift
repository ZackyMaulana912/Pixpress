import Foundation

/// Results are written to a temporary file on the same volume first, and only
/// moved next to the original once they are complete.
enum CompressionOutput {
    static func temporaryURL(nextTo input: URL, pathExtension: String) throws -> URL {
        let directory = try FileManager.default.url(
            for: .itemReplacementDirectory,
            in: .userDomainMask,
            appropriateFor: input,
            create: true
        )
        return directory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension(pathExtension)
    }

    static func discardTemporary(_ temporary: URL) {
        try? FileManager.default.removeItem(at: temporary.deletingLastPathComponent())
    }

    /// Keeps the result only when it is strictly smaller than the original.
    /// Otherwise the temporary file is left for `discardTemporary`.
    static func finish(temporary: URL, input: URL, pathExtension: String) throws -> CompressionResult {
        guard let newSize = byteCount(of: temporary) else { throw CompressionError.writeFailed }
        if let originalSize = byteCount(of: input), newSize >= originalSize {
            return .alreadyOptimal
        }
        let output = try OutputNaming.place(temporary, nextTo: input, pathExtension: pathExtension)
        return .compressed(output: output, byteCount: byteCount(of: output) ?? 0)
    }

    static func byteCount(of url: URL) -> Int64? {
        (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize).flatMap { $0.map(Int64.init) }
    }
}
