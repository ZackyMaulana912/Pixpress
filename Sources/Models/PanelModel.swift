import Foundation
import Observation

@MainActor
@Observable
final class PanelModel {
    var mode: ProcessingMode = .compress
}
