import AppKit
import SwiftUI

struct FileRow: View {
    let job: FileJob
    let onRemove: () -> Void

    @State private var isHovered = false

    var body: some View {
        HStack(spacing: 10) {
            Image(nsImage: NSWorkspace.shared.icon(forFile: job.url.path))
                .resizable()
                .frame(width: 28, height: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(job.name)
                    .font(.callout)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Text(sizeText)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            Button("Hapus dari daftar", systemImage: "xmark.circle.fill", action: onRemove)
                .labelStyle(.iconOnly)
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .opacity(isHovered ? 1 : 0)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(.quaternary.opacity(isHovered ? 1 : 0), in: .rect(cornerRadius: 10))
        .onHover { isHovered = $0 }
    }

    private var sizeText: String {
        guard let byteCount = job.byteCount else { return "Ukuran tidak diketahui" }
        return ByteCountFormatter.string(fromByteCount: byteCount, countStyle: .file)
    }
}
