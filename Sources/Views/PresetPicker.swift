import SwiftUI

struct PresetPicker: View {
    @Binding var selection: CompressionPreset

    var body: some View {
        VStack(spacing: 4) {
            Picker("Preset", selection: $selection) {
                ForEach(CompressionPreset.allCases) { preset in
                    Text(preset.title).tag(preset)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .controlSize(.regular)
            .help("Ringan: kualitas paling tinggi. Maksimal: file paling kecil. PNG tanpa transparansi dan WebP diubah ke JPEG.")
            Text(selection.summary)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}
