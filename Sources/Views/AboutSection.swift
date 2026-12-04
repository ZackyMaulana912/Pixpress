import AppKit
import SwiftUI

struct AboutSection: View {
    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Pixpress \(version)")
                .font(.callout.weight(.semibold))
            Text("Upscale memakai model Real-ESRGAN (lisensi BSD-3, Xintao Wang). Semua file diproses di Mac ini, tidak ada yang diunggah.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Button("Lihat lisensi Real-ESRGAN", action: openLicense)
                .buttonStyle(.link)
                .font(.caption)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassEffect(.regular, in: .rect(cornerRadius: 16))
    }

    private func openLicense() {
        guard let url = Bundle.main.url(forResource: "RealESRGAN-LICENSE", withExtension: "txt") else { return }
        NSWorkspace.shared.open(url)
    }
}
