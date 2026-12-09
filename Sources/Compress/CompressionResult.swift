import Foundation

enum CompressionResult: Equatable, Sendable {
    case compressed(output: URL, byteCount: Int64)
    case alreadyOptimal
}

enum CompressionError: LocalizedError, Equatable {
    case unsupportedType
    case unreadable
    case multipleImages
    case protectedPDF
    case protectedVideo
    case noVideoTrack
    case writeFailed

    var errorDescription: String? {
        switch self {
        case .unsupportedType: "Tipe file tidak didukung"
        case .unreadable: "File tidak bisa dibaca"
        case .multipleImages: "Gambar animasi atau berisi banyak gambar belum didukung"
        case .protectedPDF: "PDF berpassword belum didukung"
        case .protectedVideo: "Video yang dilindungi DRM tidak bisa diproses"
        case .noVideoTrack: "File ini tidak berisi gambar video"
        case .writeFailed: "Gagal menyimpan hasil"
        }
    }
}
