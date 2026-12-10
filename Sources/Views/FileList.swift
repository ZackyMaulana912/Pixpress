import SwiftUI

struct FileList: View {
    let jobs: [FileJob]
    let onRemove: (FileJob) -> Void
    let onCancel: (FileJob) -> Void

    var body: some View {
        Group {
            if jobs.isEmpty {
                Text("Belum ada file")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 4) {
                        ForEach(jobs) { job in
                            FileRow(job: job, onRemove: { onRemove(job) }, onCancel: { onCancel(job) })
                        }
                    }
                }
                .scrollIndicators(.automatic)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
