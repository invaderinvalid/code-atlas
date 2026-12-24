import Foundation

enum SourceScanner {
    private static let markers: [String: String] = [
        ".git": "Git", "package.json": "Node", "pyproject.toml": "Python", "requirements.txt": "Python",
        "Cargo.toml": "Rust", "go.mod": "Go", "Package.swift": "Swift", ".xcodeproj": "Xcode",
        "pom.xml": "Java", "build.gradle": "Gradle", "Gemfile": "Ruby", "composer.json": "PHP"
    ]
    private static let ignored = ["node_modules", ".venv", ".git", ".build", "build", "dist", ".next", ".turbo", "DerivedData"]

    static func discover(in root: URL) throws -> [DiscoveredProject] {
        guard root.startAccessingSecurityScopedResource() else { throw CocoaError(.fileReadNoPermission) }
        defer { root.stopAccessingSecurityScopedResource() }
        let keys: Set<URLResourceKey> = [.isDirectoryKey, .nameKey]
        guard let enumerator = FileManager.default.enumerator(at: root, includingPropertiesForKeys: Array(keys), options: [.skipsPackageDescendants], errorHandler: { _, _ in true }) else { throw CocoaError(.fileReadUnknown) }
        var results: [DiscoveredProject] = []
        while let directory = enumerator.nextObject() as? URL {
            let values = try? directory.resourceValues(forKeys: keys)
            guard values?.isDirectory == true else { continue }
            if ignored.contains(directory.lastPathComponent) { enumerator.skipDescendants(); continue }
            let depth = directory.pathComponents.count - root.pathComponents.count
            if depth > 5 { enumerator.skipDescendants(); continue }
            let tech = technologies(in: directory)
            if !tech.isEmpty { results.append(DiscoveredProject(folderURL: directory, name: directory.lastPathComponent, technologies: tech)) }
            if results.count >= 250 { break }
        }
        return results.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    static func technologies(in directory: URL) -> [String] {
        let contents = (try? FileManager.default.contentsOfDirectory(atPath: directory.path)) ?? []
        var found = Set<String>()
        for marker in contents {
            if marker.hasSuffix(".xcodeproj") { found.insert("Xcode") }
            if let technology = markers[marker] { found.insert(technology) }
        }
        return found.sorted()
    }
}
