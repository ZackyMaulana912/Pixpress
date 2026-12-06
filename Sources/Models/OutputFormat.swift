import Foundation

/// The image format results are saved in. Automatic keeps JPEG and HEIC as
/// they are and turns PNG without transparency and WebP into JPEG.
enum OutputFormat: String, CaseIterable, Identifiable, Sendable {
    case automatic
    case jpeg
    case heic

    static let `default`: OutputFormat = .automatic

    var id: String { rawValue }

    var title: String {
        switch self {
        case .automatic: "Otomatis"
        case .jpeg: "JPEG"
        case .heic: "HEIC"
        }
    }

    var explanation: String {
        switch self {
        case .automatic: "JPEG dan HEIC tetap. PNG tanpa transparansi dan WebP jadi JPEG."
        case .jpeg: "Semua gambar jadi JPEG, bisa dibuka di mana saja. Bagian transparan jadi putih."
        case .heic: "Semua gambar jadi HEIC, ukuran file lebih kecil dari JPEG. Bagian transparan tetap."
        }
    }
}
