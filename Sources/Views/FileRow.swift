import AppKit
import SwiftUI

struct FileRow: View {
    let job: FileJob
    let onRemove: () -> Void
    let onCancel: () -> Void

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
                detail
                    .font(.caption)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
            trailing
                .frame(minWidth: 20, alignment: .trailing)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(.quaternary.opacity(isHovered ? 1 : 0), in: .rect(cornerRadius: 10))
        .onHover { isHovered = $0 }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var detail: some View {
        switch job.state {
        case .waiting:
            Text("\(originalSize) · Menunggu\(scaleNote)")
                .foregroundStyle(.secondary)
        case .processing:
            Text(processingText)
                .foregroundStyle(.secondary)
                .monospacedDigit()
        case .compressed(_, let byteCount):
            HStack(spacing: 4) {
                Text("\(originalSize) → \(Self.format(byteCount))")
                    .foregroundStyle(.secondary)
                if let saving = savingPercent(newByteCount: byteCount) {
                    Text("-\(saving)%")
                        .fontWeight(.semibold)
                        .foregroundStyle(.tint)
                }
            }
        case .alreadyOptimal:
            Text("\(originalSize) · Sudah optimal")
                .foregroundStyle(.secondary)
        case .upscaled(_, let byteCount, let width, let height):
            Text("\(width) × \(height) px · \(Self.format(byteCount))")
                .foregroundStyle(.secondary)
        case .failed(let message):
            Text(message)
                .foregroundStyle(.orange)
        case .cancelled:
            Text("\(originalSize) · Dibatalkan")
                .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private var trailing: some View {
        if isHovered && canCancel {
            Button("Batalkan", systemImage: "stop.circle.fill", action: onCancel)
                .help("Batalkan")
                .labelStyle(.iconOnly)
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
        } else if isHovered && !job.state.isPending {
            HStack(spacing: 6) {
                if let output = job.state.output {
                    Button("Tampilkan di Finder", systemImage: "magnifyingglass.circle.fill") {
                        NSWorkspace.shared.activateFileViewerSelecting([output])
                    }
                    .help("Tampilkan hasil di Finder")
                }
                Button("Hapus dari daftar", systemImage: "xmark.circle.fill", action: onRemove)
                    .help("Hapus dari daftar")
            }
            .labelStyle(.iconOnly)
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
        } else {
            switch job.state {
            case .waiting:
                Image(systemName: "clock")
                    .foregroundStyle(.secondary)
            case .processing:
                if let progress = job.progress {
                    ProgressView(value: progress)
                        .progressViewStyle(.circular)
                        .controlSize(.small)
                } else {
                    ProgressView()
                        .controlSize(.small)
                }
            case .compressed, .upscaled:
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(.tint)
            case .alreadyOptimal:
                Image(systemName: "checkmark.circle")
                    .foregroundStyle(.secondary)
            case .failed:
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
            case .cancelled:
                Image(systemName: "xmark.circle")
                    .foregroundStyle(.secondary)
            }
        }
    }

    /// Matches what the queue can stop: anything still waiting, plus a running
    /// video or upscale. A running photo or PDF finishes within moments.
    private var canCancel: Bool {
        switch job.state {
        case .waiting: true
        case .processing: job.mode == .upscale || job.isVideo
        default: false
        }
    }

    private var scaleNote: String {
        job.mode == .upscale ? " · \(job.scale.title)" : ""
    }

    private var processingText: String {
        switch job.mode {
        case .upscale:
            guard let progress = job.progress else { return "Menyiapkan model..." }
            if progress >= 1 { return "Menyimpan hasil..." }
            return "Memperbesar \(job.scale.title) · \(Int(progress * 100))%"
        case .compress:
            // Only videos report progress; photos and PDFs finish quickly.
            guard let progress = job.progress else { return "\(originalSize) · Memproses..." }
            if progress >= 1 { return "\(originalSize) · Menyimpan hasil..." }
            return "\(originalSize) · Memproses \(Int(progress * 100))%"
        }
    }

    private var originalSize: String {
        job.byteCount.map(Self.format) ?? "Ukuran tidak diketahui"
    }

    private func savingPercent(newByteCount: Int64) -> Int? {
        guard let original = job.byteCount, original > 0 else { return nil }
        return Int((1 - Double(newByteCount) / Double(original)) * 100)
    }

    private static func format(_ byteCount: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: byteCount, countStyle: .file)
    }
}
