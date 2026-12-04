import Foundation
import PDFKit
import Quartz

/// Recompresses the images inside a PDF with a Quartz filter, the same
/// mechanism as Preview's "Reduce File Size". Text and vector content are
/// written back as they are, so text pages are never rasterized.
enum PDFCompressor {
    struct ImageSettings: Equatable {
        let quality: Double
        let resolution: Int
        let maxPixels: Int
    }

    // PDFDocument.h documents this options key for passing a QuartzFilter.
    private static let quartzFilterOption = PDFDocumentWriteOption(rawValue: "QuartzFilter")

    /// From best quality to smallest file. Each preset searches its own slice.
    /// Kept at 300 dpi or below: a resolution above an image's own makes the
    /// filter enlarge it, and the file grows several times over.
    static let ladder: [ImageSettings] = [
        ImageSettings(quality: 0.92, resolution: 300, maxPixels: 5000),
        ImageSettings(quality: 0.85, resolution: 250, maxPixels: 4000),
        ImageSettings(quality: 0.78, resolution: 200, maxPixels: 3500),
        ImageSettings(quality: 0.70, resolution: 170, maxPixels: 3000),
        ImageSettings(quality: 0.62, resolution: 150, maxPixels: 2500),
        ImageSettings(quality: 0.55, resolution: 120, maxPixels: 2000),
        ImageSettings(quality: 0.45, resolution: 100, maxPixels: 1600),
        ImageSettings(quality: 0.35, resolution: 85, maxPixels: 1400),
    ]

    static func ladderRange(for preset: CompressionPreset) -> ClosedRange<Int> {
        switch preset {
        case .light: 0...3
        case .balanced: 2...5
        case .maximum: 4...7
        }
    }

    private static func filter(for settings: ImageSettings) -> QuartzFilter? {
        let properties: [String: Any] = [
            "Name": "Pixpress",
            "FilterType": 1,
            "Domains": ["Applications": true],
            "FilterData": [
                "ColorSettings": [
                    "ImageSettings": [
                        "Compression Quality": settings.quality,
                        "ImageCompression": "ImageJPEGCompress",
                        "ImageScaleSettings": [
                            "ImageResolution": settings.resolution,
                            "ImageScaleInterpolate": true,
                            "ImageSizeMax": settings.maxPixels,
                            "ImageSizeMin": 0,
                        ],
                    ],
                ],
            ],
        ]
        return QuartzFilter(properties: properties)
    }

    /// Synchronous and CPU heavy: call it off the main thread.
    static func compress(_ input: URL, preset: CompressionPreset, keepsMetadata: Bool) throws -> CompressionResult {
        guard let document = PDFDocument(url: input) else { throw CompressionError.unreadable }
        // Saving would drop the encryption, so protected files are left alone.
        guard !document.isEncrypted else { throw CompressionError.protectedPDF }

        if !keepsMetadata {
            let title = document.documentAttributes?[PDFDocumentAttribute.titleAttribute]
            document.documentAttributes = title.map { [PDFDocumentAttribute.titleAttribute: $0] } ?? [:]
        }

        let pathExtension = input.pathExtension.isEmpty ? "pdf" : input.pathExtension
        let temporary = try CompressionOutput.temporaryURL(nextTo: input, pathExtension: pathExtension)
        let folder = temporary.deletingLastPathComponent()
        defer { CompressionOutput.discardTemporary(temporary) }

        // Every try is written into the same temporary folder, which is removed afterwards.
        let originalSize = CompressionOutput.byteCount(of: input) ?? 0
        let targetBytes = Int64(Double(originalSize) * (1 - preset.targetReduction))
        let candidates = Array(ladderRange(for: preset))
        let chosen = try TargetSearch.first(candidates, atMost: targetBytes) { index -> (output: URL, byteCount: Int64) in
            let url = folder.appendingPathComponent("try-\(index)").appendingPathExtension(pathExtension)
            guard let filter = filter(for: ladder[index]),
                  document.write(to: url, withOptions: [quartzFilterOption: filter]),
                  let byteCount = CompressionOutput.byteCount(of: url)
            else { throw CompressionError.writeFailed }
            return (url, byteCount)
        }
        return try CompressionOutput.finish(temporary: chosen, input: input, pathExtension: pathExtension)
    }
}
