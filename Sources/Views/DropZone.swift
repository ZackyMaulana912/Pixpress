import SwiftUI

struct DropZone: View {
    let mode: ProcessingMode
    let onDrop: ([URL]) -> Bool

    @State private var isTargeted = false
    @Environment(\.colorSchemeContrast) private var contrast

    private var strokeOpacity: Double {
        if isTargeted { return 1 }
        return contrast == .increased ? 0.8 : 0.35
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)

        VStack(spacing: 8) {
            Image(systemName: isTargeted ? "tray.and.arrow.down.fill" : "tray.and.arrow.down")
                .font(.system(size: 30, weight: .regular))
                .foregroundStyle(isTargeted ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
                .contentTransition(.symbolEffect(.replace))
            Text(isTargeted ? "Lepaskan untuk menambahkan" : "Tarik file ke sini")
                .font(.callout.weight(.medium))
            Text(hint)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 140)
        .glassEffect(isTargeted ? .regular.tint(.accentColor.opacity(0.35)) : .regular, in: shape)
        .overlay {
            shape
                .strokeBorder(
                    isTargeted ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary),
                    style: StrokeStyle(lineWidth: isTargeted ? 2 : 1.5, dash: isTargeted ? [] : [6, 5])
                )
                .opacity(strokeOpacity)
        }
        .scaleEffect(isTargeted ? 1.02 : 1)
        .animation(.smooth(duration: 0.2), value: isTargeted)
        .dropDestination(for: URL.self) { urls, _ in
            onDrop(urls)
        } isTargeted: { targeted in
            isTargeted = targeted
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Area untuk menaruh file")
    }

    private var hint: String {
        switch mode {
        case .compress: "JPEG, HEIC, PNG, WebP, PDF, MOV, MP4"
        case .upscale: "JPEG, HEIC, PNG, WebP"
        }
    }
}
