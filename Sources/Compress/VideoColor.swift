import AVFoundation

/// HDR video (HLG or PQ, which iPhones record) is read in 10 bits, which makes
/// the encoder write 10-bit HEVC (Main10). Read in 8 bits, it would lose its
/// extra range. The color labels travel with the frames on their own.
struct VideoColor: Equatable {
    let isHDR: Bool

    private static let hdrTransferFunctions: Set<String> = [
        kCMFormatDescriptionTransferFunction_ITU_R_2100_HLG as String,
        kCMFormatDescriptionTransferFunction_SMPTE_ST_2084_PQ as String,
    ]

    init(format: CMFormatDescription?) {
        let transfer = format.flatMap {
            CMFormatDescriptionGetExtension($0, extensionKey: kCMFormatDescriptionExtension_TransferFunction) as? String
        }
        isHDR = transfer.map(Self.hdrTransferFunctions.contains) ?? false
    }

    var pixelFormat: OSType {
        isHDR ? kCVPixelFormatType_420YpCbCr10BiPlanarVideoRange : kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange
    }
}
