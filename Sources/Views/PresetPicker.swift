import SwiftUI

struct PresetPicker: View {
    @Binding var selection: CompressionPreset
    let outputFormat: OutputFormat

    private var caption: String {
        switch outputFormat {
        case .automatic: selection.summary
        case .jpeg, .heic: "\(selection.summary) · jadi \(outputFormat.title)"
        }
    }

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
            .help("Ringan: kualitas paling tinggi. Maksimal: file paling kecil. Format hasil diatur di Pengaturan.")
            Text(caption)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}
