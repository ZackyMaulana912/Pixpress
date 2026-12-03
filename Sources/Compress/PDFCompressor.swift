import Foundation
import PDFKit
import Quartz

/// Recompresses the images inside a PDF with a Quartz filter, the same
/// mechanism as Preview's "Reduce File Size". Text and vector content are
/// written back as they are, so text pages are never rasterized.
enum PDFCompressor {
    private struct ImageSettings {
        let quality: Double
        let resolution: Int
        let maxPixels: Int
    }

    // PDFDocument.h documents this options key for passing a QuartzFilter.
    private static let quartzFilterOption = PDFDocumentWriteOption(rawValue: "QuartzFilter")

    private static func imageSettings(for preset: CompressionPreset) -> ImageSettings {
        switch preset {
        case .light: ImageSettings(quality: 0.85, resolution: 300, maxPixels: 4000)
        case .balanced: ImageSettings(quality: 0.72, resolution: 200, maxPixels: 3000)
        case .maximum: ImageSettings(quality: 0.55, resolution: 120, maxPixels: 2000)
        }
    }

    private static func filter(for preset: CompressionPreset) -> QuartzFilter? {
        let settings = imageSettings(for: preset)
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
        guard let filter = filter(for: preset) else { throw CompressionError.writeFailed }

        if !keepsMetadata {
            let title = document.documentAttributes?[PDFDocumentAttribute.titleAttribute]
            document.documentAttributes = title.map { [PDFDocumentAttribute.titleAttribute: $0] } ?? [:]
        }

        let pathExtension = input.pathExtension.isEmpty ? "pdf" : input.pathExtension
        let temporary = try CompressionOutput.temporaryURL(nextTo: input, pathExtension: pathExtension)
        defer { CompressionOutput.discardTemporary(temporary) }

        guard document.write(to: temporary, withOptions: [quartzFilterOption: filter]) else {
            throw CompressionError.writeFailed
        }
        return try CompressionOutput.finish(temporary: temporary, input: input, pathExtension: pathExtension)
    }
}
