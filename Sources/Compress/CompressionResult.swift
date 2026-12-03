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
    case writeFailed

    var errorDescription: String? {
        switch self {
        case .unsupportedType: "Tipe file tidak didukung"
        case .unreadable: "File tidak bisa dibaca"
        case .multipleImages: "Gambar animasi atau berisi banyak gambar belum didukung"
        case .protectedPDF: "PDF berpassword belum didukung"
        case .writeFailed: "Gagal menyimpan hasil"
        }
    }
}
