import Foundation
import Testing
@testable import Pixpress

@MainActor
struct JobQueueTests {
    private func waitUntilIdle(_ model: PanelModel, counting counted: (FileJob) -> Bool = { _ in true }) async throws -> Int {
        var peak = 0
        let deadline = ContinuousClock.now + .seconds(60)
        while model.isProcessing, ContinuousClock.now < deadline {
            peak = max(peak, model.jobs.filter { $0.state == .processing && counted($0) }.count)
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
        let queue = JobQueue(model: model, settings: AppSettings(defaults: MemoryStore()))

        #expect(queue.add([bad] + images))
        let peak = try await waitUntilIdle(model)

        #expect(!model.isProcessing)
        #expect(peak == JobQueue.maxConcurrent)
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
        let queue = JobQueue(model: model, settings: AppSettings(defaults: MemoryStore()))

        #expect(queue.add([image]))
        #expect(!queue.add([image]))
        _ = try await waitUntilIdle(model)

        #expect(queue.add([image]))
        #expect(model.jobs.count == 1)
        _ = try await waitUntilIdle(model)
        #expect(files.contents() == ["foto-pixpress-2.jpg", "foto-pixpress.jpg", "foto.jpg"])
    }

    @Test func upscalesOneAtATimeAndRejectsPdf() async throws {
        let files = try TestFiles()
        defer { files.remove() }
        let pdf = files.url("dokumen.pdf")
        try Data("%PDF-1.4\n%%EOF\n".utf8).write(to: pdf)
        let images = (0..<3).map {
            files.writeImage("foto\($0).jpg", type: "public.jpeg", quality: 0.9, image: TestFiles.makeImage(width: 400, height: 300))
        }
        let model = PanelModel()
        model.mode = .upscale
        let settings = AppSettings(defaults: MemoryStore())
        settings.upscaleScale = .quadruple
        let queue = JobQueue(model: model, settings: settings)

        queue.add([pdf] + images)
        let peak = try await waitUntilIdle(model)

        #expect(peak == 1)
        #expect(model.jobs.first?.state == .failed(message: "Upscale hanya untuk gambar"))
        let sizes = model.jobs.compactMap { job -> Int? in
            if case .upscaled(_, _, let width, _) = job.state { return width }
            return nil
        }
        #expect(sizes == [1600, 1600, 1600])
        #expect(files.contents().filter { $0.contains("-pixpress-4x") }.count == 3)
    }

    @Test func settingsChangedAfterDropDoNotAffectQueuedFiles() async throws {
        let files = try TestFiles()
        defer { files.remove() }
        let image = files.writeImage("foto.jpg", type: "public.jpeg", quality: 0.9, image: TestFiles.makeImage(width: 300, height: 200))
        let model = PanelModel()
        model.mode = .upscale
        let settings = AppSettings(defaults: MemoryStore())
        settings.upscaleScale = .double
        let queue = JobQueue(model: model, settings: settings)

        queue.add([image])
        settings.upscaleScale = .quadruple
        _ = try await waitUntilIdle(model)

        #expect(files.contents() == ["foto-pixpress-2x.jpg", "foto.jpg"])
    }

    @Test func outputFormatIsTakenWhenTheFileIsDropped() async throws {
        let files = try TestFiles()
        defer { files.remove() }
        let image = files.writeImage("foto.jpg", type: "public.jpeg", quality: 0.98)
        let settings = AppSettings(defaults: MemoryStore())
        settings.outputFormat = .heic
        let model = PanelModel()
        let queue = JobQueue(model: model, settings: settings)

        #expect(queue.add([image]))
        settings.outputFormat = .jpeg
        _ = try await waitUntilIdle(model)

        #expect(model.jobs.first?.outputFormat == .heic)
        #expect(files.contents() == ["foto-pixpress.heic", "foto.jpg"])
    }

    @Test func videosAreCompressedOneAtATimeAlongsidePhotos() async throws {
        let files = try TestFiles()
        defer { files.remove() }
        var videos: [URL] = []
        for index in 0..<2 {
            videos.append(try await files.writeVideo("klip\(index).mov"))
        }
        let images = (0..<2).map {
            files.writeImage("foto\($0).jpg", type: "public.jpeg", quality: 0.98)
        }
        let model = PanelModel()
        let queue = JobQueue(model: model, settings: AppSettings(defaults: MemoryStore()))

        #expect(queue.add(videos + images))
        let peakVideos = try await waitUntilIdle(model, counting: \.isVideo)

        #expect(peakVideos == JobQueue.maxConcurrentVideos)
        #expect(model.jobs.filter(\.isVideo).count == 2)
        #expect(model.jobs.allSatisfy { $0.state.output != nil })
        #expect(files.contents() == [
            "foto0-pixpress.jpg", "foto0.jpg", "foto1-pixpress.jpg", "foto1.jpg",
            "klip0-pixpress.mp4", "klip0.mov", "klip1-pixpress.mp4", "klip1.mov",
        ])
    }

    @Test func videoIsRejectedInUpscaleMode() async throws {
        let files = try TestFiles()
        defer { files.remove() }
        let video = try await files.writeVideo("klip.mov")
        let model = PanelModel()
        model.mode = .upscale
        let queue = JobQueue(model: model, settings: AppSettings(defaults: MemoryStore()))

        queue.add([video])
        _ = try await waitUntilIdle(model)

        #expect(model.jobs.first?.state == .failed(message: "Upscale hanya untuk gambar"))
        #expect(files.contents() == ["klip.mov"])
    }

    @Test func cancelledWaitingFileIsSkipped() async throws {
        let files = try TestFiles()
        defer { files.remove() }
        let first = try await files.writeVideo("klip0.mov", width: 1280, height: 720, seconds: 4)
        let second = try await files.writeVideo("klip1.mov")
        let model = PanelModel()
        let queue = JobQueue(model: model, settings: AppSettings(defaults: MemoryStore()))

        queue.add([first, second])
        let waiting = try #require(model.jobs.last)
        #expect(waiting.state == .waiting)
        queue.cancel(waiting.id)
        #expect(model.job(withID: waiting.id)?.state == .cancelled)
        _ = try await waitUntilIdle(model)

        #expect(model.job(withID: waiting.id)?.state == .cancelled)
        #expect(files.contents() == ["klip0-pixpress.mp4", "klip0.mov", "klip1.mov"])
    }

    @Test func cancelledRunningVideoStopsAndLeavesNothingBehind() async throws {
        let files = try TestFiles()
        defer { files.remove() }
        let video = try await files.writeVideo("klip.mov", width: 1280, height: 720, seconds: 6)
        let model = PanelModel()
        let queue = JobQueue(model: model, settings: AppSettings(defaults: MemoryStore()))

        queue.add([video])
        let job = try #require(model.jobs.first)
        let deadline = ContinuousClock.now + .seconds(30)
        while model.job(withID: job.id)?.progress == nil, ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(2))
        }
        queue.cancel(job.id)
        _ = try await waitUntilIdle(model)

        #expect(model.job(withID: job.id)?.state == .cancelled)
        #expect(files.contents() == ["klip.mov"])
    }
}
