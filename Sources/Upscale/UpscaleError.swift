import Foundation

enum UpscaleError: LocalizedError, Equatable {
    case notAnImage
    case tooLarge(maxSide: Int)
    case modelUnavailable

    var errorDescription: String? {
        switch self {
        case .notAnImage: "Upscale hanya untuk gambar"
        case .tooLarge(let maxSide): "Hasil terlalu besar, maksimal \(maxSide) px"
        case .modelUnavailable: "Model upscale tidak bisa dimuat"
        }
    }
}
