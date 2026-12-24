import SwiftUI

struct CleanerView: View {
    @EnvironmentObject private var store: ProjectStore
    @Environment(\.dismiss) private var dismiss
    let project: Project
    @State private var selected = Set<CleanupItem.ID>()

    private var items: [CleanupItem] { project.lastScan?.cleanupItems ?? [] }
    private var selectedItems: [CleanupItem] { items.filter { selected.contains($0.id) } }
    private var selectedBytes: Int64 { selectedItems.reduce(0) { $0 + $1.bytes } }

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Review Cleanup").font(.title2.bold())
                Text("Only regenerable files are listed. Selected items are moved to Trash.").foregroundStyle(.secondary)
            }.frame(maxWidth: .infinity, alignment: .leading).padding(24)
            List(items, selection: $selected) { item in
                HStack(spacing: 12) {
                    Image(systemName: item.category.symbol).foregroundStyle(.secondary)
                    VStack(alignment: .leading) {
                        Text(item.relativePath)
                        Text(item.category.title).font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Text(item.bytes.formatted(.byteCount(style: .file))).monospacedDigit().foregroundStyle(.secondary)
                }.tag(item.id)
            }
            Divider()
            HStack {
                Button(selected.count == items.count ? "Deselect All" : "Select All") {
                    selected = selected.count == items.count ? [] : Set(items.map(\.id))
                }
                Spacer()
                Text("\(selectedBytes.formatted(.byteCount(style: .file))) selected").foregroundStyle(.secondary)
                Button("Move to Trash") { store.clean(selectedItems, from: project); dismiss() }
                    .buttonStyle(.borderedProminent).disabled(selected.isEmpty)
            }.padding(18)
        }
        .frame(minWidth: 620, minHeight: 450)
        .onAppear { selected = Set(items.map(\.id)) }
    }
}
