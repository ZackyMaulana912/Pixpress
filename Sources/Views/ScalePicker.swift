import SwiftUI

struct ScalePicker: View {
    @Binding var selection: UpscaleScale

    var body: some View {
        Picker("Skala", selection: $selection) {
            ForEach(UpscaleScale.allCases) { scale in
                Text(scale.title).tag(scale)
            }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .controlSize(.regular)
        .help("Seberapa besar hasilnya dibanding gambar asli. Sisi terpanjang hasil maksimal \(Upscaler.maxOutputSide) px.")
    }
}
