import SwiftUI

struct SettingsView: View {
    @Bindable var settings: AppSettings

    private var autoCloseBinding: Binding<Double> {
        Binding(
            get: { Double(settings.autoCloseSeconds) },
            set: { settings.autoCloseSeconds = Int($0.rounded()) }
        )
    }

    private var range: ClosedRange<Double> {
        Double(AppSettings.autoCloseRange.lowerBound)...Double(AppSettings.autoCloseRange.upperBound)
    }

    var body: some View {
        VStack(spacing: 12) {
            autoCloseSection
            metadataSection
            AboutSection()
        }
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private var metadataSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Pertahankan metadata")
                    .font(.callout.weight(.semibold))
                Spacer()
                Toggle("Pertahankan metadata", isOn: $settings.keepsMetadata)
                    .toggleStyle(.switch)
                    .labelsHidden()
            }
            Text("Kalau mati, info kamera (EXIF), lokasi GPS, dan penulis PDF dihapus dari hasil. Arah foto tetap disimpan.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassEffect(.regular, in: .rect(cornerRadius: 16))
    }

    private var autoCloseSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Tutup otomatis")
                .font(.callout.weight(.semibold))
            HStack(spacing: 12) {
                Slider(value: autoCloseBinding, in: range, step: 1) {
                    Text("Tutup otomatis")
                } minimumValueLabel: {
                    Text("\(AppSettings.autoCloseRange.lowerBound)")
                } maximumValueLabel: {
                    Text("\(AppSettings.autoCloseRange.upperBound)")
                }
                .labelsHidden()
                Text("\(settings.autoCloseSeconds) detik")
                    .font(.callout.monospacedDigit())
                    .frame(width: 64, alignment: .trailing)
            }
            Text("Panel tertutup sendiri kalau tidak dipakai. Hitungan berhenti selama kursor ada di atas panel.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassEffect(.regular, in: .rect(cornerRadius: 16))
    }
}
