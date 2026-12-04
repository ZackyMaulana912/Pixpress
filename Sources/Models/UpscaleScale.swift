import Foundation

enum UpscaleScale: Int, CaseIterable, Identifiable, Sendable {
    case double = 2
    case quadruple = 4

    static let `default`: UpscaleScale = .double

    var id: Int { rawValue }

    var title: String { "\(rawValue)x" }
}
