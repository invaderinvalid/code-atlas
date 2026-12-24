import AppKit
import SwiftUI

private struct FileEntry: Identifiable {
    let url: URL
    let isDirectory: Bool
    var id: String { url.path }
}

/// A deliberately shallow browser. Rendering recursive trees for a large code source can freeze SwiftUI.
struct ProjectFiles: View {
    @EnvironmentObject private var store: ProjectStore
    let project: Project
    @State private var root: URL?
    @State private var currentFolder: URL?
    @State private var items: [FileEntry] = []
    @State private var omittedCount = 0
    @State private var newFolder = false
    @State private var newFile = false
    @State private var newPath = ""

    var body: some View {
        GroupBox("Project Files") {
            VStack(alignment: .leading, spacing: 10) {
                browserToolbar
                if items.isEmpty {
                    Text("This folder is empty.").foregroundStyle(.secondary).padding(.vertical, 8)
                } else {
                    LazyVStack(alignment: .leading, spacing: 2) {
                        ForEach(items) { item in fileRow(item) }
                        if omittedCount > 0 { Text("Showing the first \(items.count) items. Open the folder in Finder to view \(omittedCount) more.").font(.caption).foregroundStyle(.secondary).padding(.top, 6) }
                    }
                }
            }.padding(6)
        }
        .task(id: project.id) { reset() }
        .alert("New Folder", isPresented: $newFolder) {
            TextField("Name or relative path", text: $newPath)
            Button("Cancel", role: .cancel) { }
            Button("Create") { create(isFolder: true) }
        } message: { Text("Example: docs/research") }
        .alert("New File", isPresented: $newFile) {
            TextField("Name or relative path", text: $newPath)
            Button("Cancel", role: .cancel) { }
            Button("Create") { create(isFolder: false) }
        } message: { Text("Example: bridge.swift") }
    }

    private var browserToolbar: some View {
        HStack(spacing: 9) {
            Button { goUp() } label: { Image(systemName: "chevron.left") }.disabled(currentFolder == root)
            Text(relativePath).lineLimit(1).font(.callout).foregroundStyle(.secondary)
            Spacer()
            Button("Reveal", systemImage: "arrow.up.forward.app") { if let currentFolder { NSWorkspace.shared.activateFileViewerSelecting([currentFolder]) } }
            Button("New Folder", systemImage: "folder.badge.plus") { newPath = ""; newFolder = true }
            Button("New File", systemImage: "doc.badge.plus") { newPath = ""; newFile = true }
        }
    }

    @ViewBuilder private func fileRow(_ item: FileEntry) -> some View {
        HStack {
            Image(systemName: item.isDirectory ? "folder.fill" : "doc").foregroundStyle(item.isDirectory ? Color.accentColor : Color.secondary)
            Text(item.url.lastPathComponent).lineLimit(1)
            Spacer()
            if item.isDirectory { Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary) }
        }
        .contentShape(Rectangle())
        .onTapGesture { if item.isDirectory { currentFolder = item.url; reload() } }
        .padding(.vertical, 4)
    }

    private var relativePath: String {
        guard let root, let currentFolder else { return "" }
        let value = currentFolder.path.replacingOccurrences(of: root.path, with: "")
        return value.isEmpty ? "/" : value
    }
    private func reset() { root = store.url(for: project); currentFolder = root; reload() }
    private func goUp() { guard let root, let currentFolder, currentFolder != root else { return }; self.currentFolder = currentFolder.deletingLastPathComponent(); reload() }
    private func reload() {
        guard let folder = currentFolder, let contents = try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles]) else { items = []; omittedCount = 0; return }
        let sorted = contents.sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
        items = sorted.prefix(120).map { FileEntry(url: $0, isDirectory: (try? $0.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false) }
        omittedCount = max(0, sorted.count - items.count)
    }
    private func create(isFolder: Bool) {
        guard let root, let currentFolder else { return }
        let prefix = currentFolder.path.replacingOccurrences(of: root.path + "/", with: "")
        let path = prefix.isEmpty || prefix == root.path ? newPath : prefix + "/" + newPath
        store.createItem(named: path, isFolder: isFolder, in: project)
        reload()
    }
}

/// Shows unassigned source content without recursively walking potentially huge source folders.
struct SourceFiles: View {
    @EnvironmentObject private var store: ProjectStore
    let source: SourceLocation
    @State private var root: URL?
    @State private var currentFolder: URL?
    @State private var items: [FileEntry] = []
    @State private var omittedCount = 0
    @State private var newFolder = false
    @State private var newFile = false
    @State private var newPath = ""

    var body: some View {
        GroupBox("Unassigned Source Items") {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 9) {
                    Button { goUp() } label: { Image(systemName: "chevron.left") }.disabled(currentFolder == root)
                    Text(relativePath).lineLimit(1).font(.callout).foregroundStyle(.secondary)
                    Spacer()
                    Button("Reveal", systemImage: "arrow.up.forward.app") { if let currentFolder { NSWorkspace.shared.activateFileViewerSelecting([currentFolder]) } }
                    Button("New Folder", systemImage: "folder.badge.plus") { newPath = ""; newFolder = true }
                    Button("New File", systemImage: "doc.badge.plus") { newPath = ""; newFile = true }
                }
                Text("These items remain unassigned until you choose a folder and associate it with a project.").font(.caption).foregroundStyle(.secondary)
                if items.isEmpty { Text("No visible unassigned items.").foregroundStyle(.secondary).padding(.vertical, 8) }
                else {
                    LazyVStack(alignment: .leading, spacing: 2) {
                        ForEach(items) { item in sourceRow(item) }
                        if omittedCount > 0 { Text("Showing the first \(items.count) items. Open the folder in Finder to view \(omittedCount) more.").font(.caption).foregroundStyle(.secondary).padding(.top, 6) }
                    }
                }
            }.padding(6)
        }
        .task(id: source.id) { reset() }
        .alert("New Source Folder", isPresented: $newFolder) {
            TextField("Name or relative path", text: $newPath)
            Button("Cancel", role: .cancel) { }
            Button("Create") { create(isFolder: true) }
        }
        .alert("New Source File", isPresented: $newFile) {
            TextField("Name or relative path", text: $newPath)
            Button("Cancel", role: .cancel) { }
            Button("Create") { create(isFolder: false) }
        }
    }

    @ViewBuilder private func sourceRow(_ item: FileEntry) -> some View {
        HStack {
            Image(systemName: item.isDirectory ? "folder.fill" : "doc").foregroundStyle(item.isDirectory ? Color.accentColor : Color.secondary)
            Text(item.url.lastPathComponent).lineLimit(1)
            Spacer()
            if item.isDirectory { Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary) }
        }
        .contentShape(Rectangle()).onTapGesture { if item.isDirectory { currentFolder = item.url; reload() } }.padding(.vertical, 4)
    }

    private var relativePath: String { guard let root, let currentFolder else { return "" }; let path = currentFolder.path.replacingOccurrences(of: root.path, with: ""); return path.isEmpty ? "/" : path }
    private func reset() { root = store.url(for: source); currentFolder = root; reload() }
    private func goUp() { guard let root, let currentFolder, currentFolder != root else { return }; self.currentFolder = currentFolder.deletingLastPathComponent(); reload() }
    private func reload() {
        guard let folder = currentFolder, let contents = try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles]) else { items = []; omittedCount = 0; return }
        let projectPaths = currentFolder == root ? Set(store.projects(in: source).compactMap { store.url(for: $0)?.standardizedFileURL.path }) : []
        let sorted = contents.filter { !projectPaths.contains($0.standardizedFileURL.path) }.sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
        items = sorted.prefix(120).map { FileEntry(url: $0, isDirectory: (try? $0.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false) }
        omittedCount = max(0, sorted.count - items.count)
    }
    private func create(isFolder: Bool) {
        guard let root, let currentFolder else { return }
        let prefix = currentFolder.path.replacingOccurrences(of: root.path + "/", with: "")
        let path = prefix.isEmpty || prefix == root.path ? newPath : prefix + "/" + newPath
        store.createItem(named: path, isFolder: isFolder, in: source)
        reload()
    }
}
