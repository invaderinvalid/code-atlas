import AppKit
import Foundation

@MainActor
final class ProjectStore: ObservableObject {
    @Published private(set) var projects: [Project] = []
    @Published private(set) var sources: [SourceLocation] = []
    @Published var isScanning = false
    @Published var errorMessage: String?

    private let projectsKey = "savedProjects"
    private let sourcesKey = "savedSourceLocations"

    init() { load() }

    func requestAddProject() {
        chooseFolder(title: "Choose a project folder", message: "This becomes one project in your workspace.") { [weak self] url in
            self?.addProject(folderURL: url, sourceID: nil, technologies: SourceScanner.technologies(in: url))
        }
    }

    func requestAddSource() {
        chooseFolder(title: "Choose a source folder", message: "For example: Code, Projects, or Codex. Project Janitor will discover projects inside it.") { [weak self] url in
            self?.addSource(folderURL: url)
        }
    }

    func requestAssociateProject(with source: SourceLocation) {
        guard let sourceURL = url(for: source) else { return unavailableSource() }
        chooseFolder(title: "Associate an existing project", message: "Choose a folder inside \(source.name) to associate with this source location.") { [weak self] folderURL in
            guard let self else { return }
            let rootPath = sourceURL.standardizedFileURL.path + "/"
            guard folderURL.standardizedFileURL.path.hasPrefix(rootPath) else {
                self.errorMessage = "Choose a folder inside the selected source location."
                return
            }
            self.addProject(folderURL: folderURL, sourceID: source.id, technologies: SourceScanner.technologies(in: folderURL))
        }
    }

    func addSource(folderURL: URL) {
        do {
            let bookmark = try makeBookmark(for: folderURL)
            guard !sources.contains(where: { url(for: $0) == folderURL.standardizedFileURL }) else { return }
            let source = SourceLocation(name: folderURL.lastPathComponent, bookmark: bookmark)
            sources.append(source)
            save()
            scan(source)
        } catch {
            errorMessage = "Couldn’t save access to \(folderURL.lastPathComponent): \(error.localizedDescription)"
        }
    }

    func addProject(folderURL: URL, sourceID: UUID?, technologies: [String] = []) {
        do {
            let canonicalURL = folderURL.standardizedFileURL
            guard !projects.contains(where: { url(for: $0) == canonicalURL }) else { return }
            projects.append(Project(name: folderURL.lastPathComponent, bookmark: try makeBookmark(for: folderURL), sourceID: sourceID, technologies: technologies))
            save()
        } catch {
            errorMessage = "Couldn’t add \(folderURL.lastPathComponent): \(error.localizedDescription)"
        }
    }

    func createProject(named name: String, in source: SourceLocation) {
        guard let root = url(for: source) else { return unavailableSource() }
        guard let component = safePathComponent(name) else { errorMessage = "Use a simple folder name for the project."; return }
        let folder = root.appendingPathComponent(component, isDirectory: true)
        do {
            guard root.startAccessingSecurityScopedResource() else { throw CocoaError(.fileReadNoPermission) }
            defer { root.stopAccessingSecurityScopedResource() }
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
            addProject(folderURL: folder, sourceID: source.id)
        } catch {
            errorMessage = "Couldn’t create the project: \(error.localizedDescription)"
        }
    }

    func remove(_ project: Project) { projects.removeAll { $0.id == project.id }; save() }
    func remove(_ source: SourceLocation) { sources.removeAll { $0.id == source.id }; save() }

    func setActive(_ active: Bool, for project: Project) {
        guard let index = projects.firstIndex(where: { $0.id == project.id }) else { return }
        projects[index].isActive = active
        save()
    }

    func rename(_ project: Project, to name: String) {
        guard let index = projects.firstIndex(where: { $0.id == project.id }) else { return }
        projects[index].name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        save()
    }

    func url(for project: Project) -> URL? { resolve(bookmark: project.bookmark) }
    func url(for source: SourceLocation) -> URL? { resolve(bookmark: source.bookmark) }

    func source(for project: Project) -> SourceLocation? {
        guard let sourceID = project.sourceID else { return nil }
        return sources.first { $0.id == sourceID }
    }

    func projects(in source: SourceLocation) -> [Project] {
        projects.filter { $0.sourceID == source.id }.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    func scan(_ project: Project) {
        guard !isScanning, let folderURL = url(for: project) else { return unavailableProject() }
        isScanning = true; errorMessage = nil
        Task {
            do {
                let scan = try await Task.detached(priority: .userInitiated) { try StorageScanner.scan(folderURL) }.value
                if let index = self.projects.firstIndex(where: { $0.id == project.id }) { self.projects[index].lastScan = scan; self.save() }
            } catch { self.errorMessage = "Scan failed: \(error.localizedDescription)" }
            self.isScanning = false
        }
    }

    func scan(_ source: SourceLocation) {
        guard !isScanning, let rootURL = url(for: source) else { return unavailableSource() }
        isScanning = true; errorMessage = nil
        Task {
            do {
                let discovered = try await Task.detached(priority: .userInitiated) { try SourceScanner.discover(in: rootURL) }.value
                for found in discovered where !self.projects.contains(where: { self.url(for: $0) == found.folderURL.standardizedFileURL }) {
                    self.addProject(folderURL: found.folderURL, sourceID: source.id, technologies: found.technologies)
                }
            } catch { self.errorMessage = "Project discovery failed: \(error.localizedDescription)" }
            self.isScanning = false
        }
    }

    func createItem(named path: String, isFolder: Bool, in project: Project) {
        guard let root = url(for: project) else { return unavailableProject() }
        createItem(named: path, isFolder: isFolder, root: root)
    }

    func createItem(named path: String, isFolder: Bool, in source: SourceLocation) {
        guard let root = url(for: source) else { return unavailableSource() }
        createItem(named: path, isFolder: isFolder, root: root)
    }

    private func createItem(named path: String, isFolder: Bool, root: URL) {
        guard let relative = safeRelativePath(path) else { errorMessage = "Use a relative path inside the project, without .."; return }
        let target = root.appending(path: relative)
        do {
            guard root.startAccessingSecurityScopedResource() else { throw CocoaError(.fileWriteNoPermission) }
            defer { root.stopAccessingSecurityScopedResource() }
            if isFolder {
                try FileManager.default.createDirectory(at: target, withIntermediateDirectories: true)
            } else {
                try FileManager.default.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
                guard FileManager.default.createFile(atPath: target.path, contents: nil) else { throw CocoaError(.fileWriteUnknown) }
            }
        } catch { errorMessage = "Couldn’t create \(path): \(error.localizedDescription)" }
    }

    func clean(_ items: [CleanupItem], from project: Project) {
        guard let root = url(for: project) else { return unavailableProject() }
        do {
            guard root.startAccessingSecurityScopedResource() else { throw CocoaError(.fileReadNoPermission) }
            defer { root.stopAccessingSecurityScopedResource() }
            for item in items {
                let target = root.appending(path: item.relativePath)
                guard target.standardizedFileURL.path.hasPrefix(root.standardizedFileURL.path + "/") else { continue }
                _ = try FileManager.default.trashItem(at: target, resultingItemURL: nil)
            }
            scan(project)
        } catch { errorMessage = "Couldn’t move the selected files to Trash: \(error.localizedDescription)" }
    }

    private func chooseFolder(title: String, message: String, onChoose: @escaping (URL) -> Void) {
        let panel = NSOpenPanel()
        panel.title = title; panel.message = message; panel.prompt = "Add Folder"
        panel.canChooseFiles = false; panel.canChooseDirectories = true; panel.allowsMultipleSelection = false
        panel.begin { response in if response == .OK, let url = panel.url { onChoose(url) } }
    }

    private func makeBookmark(for url: URL) throws -> Data {
        try url.bookmarkData(options: .withSecurityScope, includingResourceValuesForKeys: nil, relativeTo: nil)
    }

    private func resolve(bookmark: Data) -> URL? {
        var stale = false
        return try? URL(resolvingBookmarkData: bookmark, options: .withSecurityScope, relativeTo: nil, bookmarkDataIsStale: &stale).standardizedFileURL
    }

    private func safePathComponent(_ name: String) -> String? {
        let value = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty || value == "." || value == ".." || value.contains("/") ? nil : value
    }

    private func safeRelativePath(_ path: String) -> String? {
        let components = path.split(separator: "/").map(String.init)
        guard !components.isEmpty, !components.contains(".."), !components.contains(where: { $0.isEmpty }) else { return nil }
        return components.joined(separator: "/")
    }

    private func unavailableProject() { errorMessage = "The project folder is unavailable. Remove it and add it again." }
    private func unavailableSource() { errorMessage = "The source folder is unavailable. Remove it and add it again." }

    private func load() {
        if let data = UserDefaults.standard.data(forKey: projectsKey) { projects = (try? JSONDecoder().decode([Project].self, from: data)) ?? [] }
        if let data = UserDefaults.standard.data(forKey: sourcesKey) { sources = (try? JSONDecoder().decode([SourceLocation].self, from: data)) ?? [] }
    }
    private func save() {
        if let data = try? JSONEncoder().encode(projects) { UserDefaults.standard.set(data, forKey: projectsKey) }
        if let data = try? JSONEncoder().encode(sources) { UserDefaults.standard.set(data, forKey: sourcesKey) }
    }
}
