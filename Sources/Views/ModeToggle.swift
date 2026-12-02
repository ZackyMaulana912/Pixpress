import SwiftUI

struct ModeToggle: View {
    @Binding var selection: ProcessingMode
    @Namespace private var glassNamespace

    var body: some View {
        GlassEffectContainer(spacing: 6) {
            HStack(spacing: 6) {
                ForEach(ProcessingMode.allCases) { mode in
                    modeButton(mode)
                }
            }
        }
        .animation(.smooth(duration: 0.25), value: selection)
    }

    private func modeButton(_ mode: ProcessingMode) -> some View {
        let isSelected = selection == mode
        return Button {
            selection = mode
        } label: {
            Label(mode.title, systemImage: mode.symbolName)
                .font(.callout.weight(isSelected ? .semibold : .regular))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .foregroundStyle(isSelected ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
        .glassEffect(
            isSelected ? .regular.tint(.accentColor).interactive() : .regular.interactive(),
            in: .capsule
        )
        .glassEffectID(mode.id, in: glassNamespace)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
