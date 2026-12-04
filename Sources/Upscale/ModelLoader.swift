import CoreML
import Foundation
import Synchronization

/// Loads the bundled Real-ESRGAN model once and keeps it for later jobs.
/// Loading takes a few seconds the first time because Core ML prepares it for the Neural Engine.
enum ModelLoader {
    static let modelName = "RealESRGAN"
    /// Must match the tile size the model was converted with (Tools/ModelConversion/convert.py).
    static let tileSize = 256
    static let modelScale = 4

    private static let cache = Mutex<MLModel?>(nil)

    static func load() throws -> MLModel {
        try cache.withLock { cached in
            if let cached { return cached }
            guard let url = Bundle.main.url(forResource: modelName, withExtension: "mlmodelc") else {
                throw UpscaleError.modelUnavailable
            }
            let configuration = MLModelConfiguration()
            configuration.computeUnits = .all
            do {
                let model = try MLModel(contentsOf: url, configuration: configuration)
                cached = model
                return model
            } catch {
                throw UpscaleError.modelUnavailable
            }
        }
    }
}
