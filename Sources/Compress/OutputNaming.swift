import Darwin
import Foundation

/// Places finished files next to the original as `name-pixpress.ext`, then
/// `name-pixpress-2.ext` and so on. Never replaces an existing file.
enum OutputNaming {
    static let suffix = "-pixpress"
    private static let maxAttempts = 1000

    static func candidate(for input: URL, pathExtension: String, index: Int, suffix: String = suffix) -> URL {
        let base = input.deletingPathExtension().lastPathComponent
        let counter = index <= 1 ? "" : "-\(index)"
        return input.deletingLastPathComponent()
            .appendingPathComponent(base + suffix + counter)
            .appendingPathExtension(pathExtension)
    }

    /// Moves `temporary` to the first free candidate name. The exclusive rename
    /// keeps two jobs from claiming the same name at the same time.
    static func place(_ temporary: URL, nextTo input: URL, pathExtension: String, suffix: String = suffix) throws -> URL {
        for index in 1...maxAttempts {
            let destination = candidate(for: input, pathExtension: pathExtension, index: index, suffix: suffix)
            if renamex_np(temporary.path, destination.path, UInt32(RENAME_EXCL)) == 0 {
                return destination
            }
            guard errno == EEXIST else {
                throw CocoaError(.fileWriteUnknown, userInfo: [NSFilePathErrorKey: destination.path])
            }
        }
        throw CocoaError(.fileWriteFileExists)
    }
}
