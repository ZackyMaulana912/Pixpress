import AppKit

/// Receives the "Compress dengan Pixpress" and "Upscale dengan Pixpress" items
/// from Finder's Services menu. Selector names must match NSMessage in Info.plist.
@MainActor
final class ServiceProvider: NSObject {
    private let onFiles: ([URL], ProcessingMode) -> Void

    init(onFiles: @escaping ([URL], ProcessingMode) -> Void) {
        self.onFiles = onFiles
    }

    @objc func compressFiles(
        _ pasteboard: NSPasteboard, userData: String?, error: AutoreleasingUnsafeMutablePointer<NSString?>
    ) {
        handle(pasteboard, mode: .compress, error: error)
    }

    @objc func upscaleFiles(
        _ pasteboard: NSPasteboard, userData: String?, error: AutoreleasingUnsafeMutablePointer<NSString?>
    ) {
        handle(pasteboard, mode: .upscale, error: error)
    }

    private func handle(
        _ pasteboard: NSPasteboard, mode: ProcessingMode, error: AutoreleasingUnsafeMutablePointer<NSString?>
    ) {
        let urls = PasteboardFiles.urls(from: pasteboard)
        guard !urls.isEmpty else {
            error.pointee = "Tidak ada file yang bisa diproses"
            return
        }
        onFiles(urls, mode)
    }
}
