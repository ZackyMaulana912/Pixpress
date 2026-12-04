import Foundation
import Testing
@testable import Pixpress

@MainActor
struct CompressQueueTests {
    private func waitUntilIdle(_ model: PanelModel) async throws -> Int {
        var peak = 0
        let deadline = ContinuousClock.now + .seconds(60)
        while model.isProcessing, ContinuousClock.now < deadline {
            peak = max(peak, model.jobs.filter { $0.state == .processing }.count)
            try await Task.sleep(for: .milliseconds(2))
        }
        return peak
    }

    @Test func runsAtMostTwoAtATimeAndOneFailureDoesNotStopTheRest() async throws {
        let files = try TestFiles()
        defer { files.remove() }
        let bad = files.url("catatan.txt")
        try Data("bukan gambar".utf8).write(to: bad)
        let images = (0..<5).map {
            files.writeImage("foto\($0).jpg", type: "public.jpeg", quality: 0.98, image: TestFiles.makeImage(width: 3000, height: 2000))
        }
        let model = PanelModel()
        let queue = CompressQueue(model: model, settings: AppSettings(defaults: MemoryStore()))

        #expect(queue.add([bad] + images))
        let peak = try await waitUntilIdle(model)

        #expect(!model.isProcessing)
        #expect(peak == CompressQueue.maxConcurrent)
        #expect(model.jobs.count == 6)
        #expect(model.jobs.first?.state == .failed(message: "Tipe file tidak didukung"))
        let compressed = model.jobs.filter {
            if case .compressed = $0.state { return true }
            return false
        }
        #expect(compressed.count == 5)
    }

    @Test func pendingFileIsNotAddedTwiceButFinishedFileCanBeRedone() async throws {
        let files = try TestFiles()
        defer { files.remove() }
        let image = files.writeImage("foto.jpg", type: "public.jpeg", quality: 0.98)
        let model = PanelModel()
        let queue = CompressQueue(model: model, settings: AppSettings(defaults: MemoryStore()))

        #expect(queue.add([image]))
        #expect(!queue.add([image]))
        _ = try await waitUntilIdle(model)

        #expect(queue.add([image]))
        #expect(model.jobs.count == 1)
        _ = try await waitUntilIdle(model)
        #expect(files.contents() == ["foto-pixpress-2.jpg", "foto-pixpress.jpg", "foto.jpg"])
    }

    @Test func upscaleIsNotAvailableYet() async throws {
        let files = try TestFiles()
        defer { files.remove() }
        let image = files.writeImage("foto.jpg", type: "public.jpeg", quality: 0.98)
        let model = PanelModel()
        model.mode = .upscale
        let queue = CompressQueue(model: model, settings: AppSettings(defaults: MemoryStore()))

        queue.add([image])
        _ = try await waitUntilIdle(model)

        #expect(model.jobs.first?.state == .failed(message: "Upscale belum tersedia"))
        #expect(files.contents() == ["foto.jpg"])
    }
}
