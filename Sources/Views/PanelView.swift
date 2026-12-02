import SwiftUI

struct PanelView: View {
    @Bindable var model: PanelModel
    let onQuit: () -> Void

    var body: some View {
        VStack(spacing: 14) {
            header
            ModeToggle(selection: $model.mode)
            DropZone(mode: model.mode) { urls in model.add(urls) }
            Spacer()
            footer
        }
        .padding(16)
        .frame(width: PanelController.panelSize.width, height: PanelController.panelSize.height, alignment: .top)
    }

    private var header: some View {
        HStack {
            Text("Pixpress")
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
                Spacer()
                Button("Keluar", systemImage: "power", action: onQuit)
                    .keyboardShortcut("q")
            }
            .buttonStyle(.glass)
            .controlSize(.regular)
        }
    }
}
