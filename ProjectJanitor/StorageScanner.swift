import Foundation

enum StorageScanner {
    private static let exactRules: [String: CleanupCategory] = [
        "node_modules": .dependencies,
        ".venv": .pythonEnvironment,
        "__pycache__": .cache,
        ".pytest_cache": .cache,
        ".mypy_cache": .cache,
        ".ruff_cache": .cache,
        ".turbo": .cache,
        ".next/cache": .cache,
        "build": .buildOutput,
        "dist": .buildOutput,
        "target": .buildOutput
    ]

    static func scan(_ root: URL) throws -> ProjectScan {
        guard root.startAccessingSecurityScopedResource() else { throw CocoaError(.fileReadNoPermission) }
        defer { root.stopAccessingSecurityScopedResource() }

        let keys: Set<URLResourceKey> = [.isDirectoryKey, .fileSizeKey, .contentModificationDateKey, .isSymbolicLinkKey]
        // Hidden files are deliberately included: most language environments and caches use dot names.
        guard let recursive = FileManager.default.enumerator(
            at: root,
            includingPropertiesForKeys: Array(keys),
            options: [.skipsPackageDescendants],
            errorHandler: { _, _ in true }
        ) else { throw CocoaError(.fileReadUnknown) }
        var total: Int64 = 0
        var cleanup: [CleanupItem] = []
        while let url = recursive.nextObject() as? URL {
            let values = try? url.resourceValues(forKeys: keys)
            guard values?.isSymbolicLink != true else {
                recursive.skipDescendants()
                continue
            }
            if values?.isDirectory == true {
                let relative = url.path.replacingOccurrences(of: root.path + "/", with: "")
                if let category = rule(for: relative) {
                    let bytes = directorySize(at: url)
                    cleanup.append(CleanupItem(relativePath: relative, category: category, bytes: bytes, updatedAt: values?.contentModificationDate ?? .distantPast))
                    total += bytes
                    recursive.skipDescendants()
                }
            } else {
                total += Int64(values?.fileSize ?? 0)
            }
        }
        return ProjectScan(scannedAt: .now, totalBytes: total, cleanupItems: cleanup.sorted { $0.bytes > $1.bytes })
    }

    private static func rule(for relativePath: String) -> CleanupCategory? {
        let components = relativePath.split(separator: "/").map(String.init)
        guard let name = components.last else { return nil }
        if let rule = exactRules[name] { return rule }
        if relativePath.hasSuffix("/.next/cache") { return .cache }
        return nil
    }

    private static func directorySize(at directory: URL) -> Int64 {
        let keys: Set<URLResourceKey> = [.fileSizeKey, .isDirectoryKey, .isSymbolicLinkKey]
        guard let contents = FileManager.default.enumerator(at: directory, includingPropertiesForKeys: Array(keys), options: [.skipsPackageDescendants]) else { return 0 }
        var bytes: Int64 = 0
        for case let url as URL in contents {
            let values = try? url.resourceValues(forKeys: keys)
            guard values?.isSymbolicLink != true, values?.isDirectory != true else { continue }
            bytes += Int64(values?.fileSize ?? 0)
        }
        return bytes
    }
}
