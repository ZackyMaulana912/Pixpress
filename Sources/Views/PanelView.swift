import SwiftUI

struct PanelView: View {
    @Bindable var model: PanelModel
    @Bindable var settings: AppSettings
    let onDrop: ([URL]) -> Bool
    let onCancel: (FileJob.ID) -> Void
    let onQuit: () -> Void

    @State private var isShowingSettings = false

    var body: some View {
        VStack(spacing: 14) {
            header
            if isShowingSettings {
                SettingsView(settings: settings)
            } else {
                ModeToggle(selection: $model.mode)
                switch model.mode {
                case .compress: PresetPicker(selection: $settings.preset, outputFormat: settings.outputFormat)
                case .upscale: ScalePicker(selection: $settings.upscaleScale)
                }
                DropZone(mode: model.mode, onDrop: onDrop)
                FileList(jobs: model.jobs, onRemove: { model.remove($0) }, onCancel: { onCancel($0.id) })
            }
            footer
        }
        .padding(16)
        .frame(width: PanelController.panelSize.width, height: PanelController.panelSize.height, alignment: .top)
    }

    private var header: some View {
        HStack {
            Text(isShowingSettings ? "Pengaturan" : "Pixpress")
                .font(.headline)
            Spacer()
            Text("Semua proses di Mac ini")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var footer: some View {
        GlassEffectContainer(spacing: 8) {
            HStack {
                if isShowingSettings {
                    Button("Kembali", systemImage: "chevron.left") { isShowingSettings = false }
                } else {
                    Button("Bersihkan", systemImage: "trash") { model.clearFinished() }
                        .disabled(!model.hasFinishedJobs)
                }
                Spacer()
                if !isShowingSettings {
                    Button("Pengaturan", systemImage: "gearshape") { isShowingSettings = true }
                        .labelStyle(.iconOnly)
                        .help("Pengaturan")
                }
                Button("Keluar", systemImage: "power", action: onQuit)
                    .keyboardShortcut("q")
            }
            .buttonStyle(.glass)
            .controlSize(.regular)
        }
    }
}
