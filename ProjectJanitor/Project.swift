import Foundation

struct Project: Identifiable, Codable, Hashable {
    var id: UUID
    var name: String
    var bookmark: Data
    var createdAt: Date
    var sourceID: UUID?
    var technologies: [String]
    var isActive: Bool
    var lastScan: ProjectScan?

    init(id: UUID = UUID(), name: String, bookmark: Data, createdAt: Date = .now, sourceID: UUID? = nil, technologies: [String] = [], isActive: Bool = true, lastScan: ProjectScan? = nil) {
        self.id = id
        self.name = name
        self.bookmark = bookmark
        self.createdAt = createdAt
        self.sourceID = sourceID
        self.technologies = technologies
        self.isActive = isActive
        self.lastScan = lastScan
    }

    private enum CodingKeys: String, CodingKey { case id, name, bookmark, createdAt, sourceID, technologies, isActive, lastScan }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try values.decode(UUID.self, forKey: .id)
        name = try values.decode(String.self, forKey: .name)
        bookmark = try values.decode(Data.self, forKey: .bookmark)
        createdAt = try values.decodeIfPresent(Date.self, forKey: .createdAt) ?? .now
        sourceID = try values.decodeIfPresent(UUID.self, forKey: .sourceID)
        technologies = try values.decodeIfPresent([String].self, forKey: .technologies) ?? []
        isActive = try values.decodeIfPresent(Bool.self, forKey: .isActive) ?? true
        lastScan = try values.decodeIfPresent(ProjectScan.self, forKey: .lastScan)
    }
}

struct SourceLocation: Identifiable, Codable, Hashable {
    var id: UUID
    var name: String
    var bookmark: Data
    var createdAt: Date

    init(id: UUID = UUID(), name: String, bookmark: Data, createdAt: Date = .now) {
        self.id = id
        self.name = name
        self.bookmark = bookmark
        self.createdAt = createdAt
    }
}

struct DiscoveredProject: Hashable {
    var folderURL: URL
    var name: String
    var technologies: [String]
}

struct ProjectScan: Codable, Hashable {
    var scannedAt: Date
    var totalBytes: Int64
    var cleanupItems: [CleanupItem]

    var reclaimableBytes: Int64 { cleanupItems.reduce(0) { $0 + $1.bytes } }
}

struct CleanupItem: Identifiable, Codable, Hashable {
    var id: UUID
    var relativePath: String
    var category: CleanupCategory
    var bytes: Int64
    var updatedAt: Date

    init(id: UUID = UUID(), relativePath: String, category: CleanupCategory, bytes: Int64, updatedAt: Date) {
        self.id = id
        self.relativePath = relativePath
        self.category = category
        self.bytes = bytes
        self.updatedAt = updatedAt
    }
}

enum CleanupCategory: String, Codable, CaseIterable, Identifiable {
    case dependencies
    case pythonEnvironment
    case cache
    case buildOutput

    var id: String { rawValue }

    var title: String {
        switch self {
        case .dependencies: "Dependencies"
        case .pythonEnvironment: "Python environment"
        case .cache: "Cache"
        case .buildOutput: "Build output"
        }
    }

    var symbol: String {
        switch self {
        case .dependencies: "shippingbox"
        case .pythonEnvironment: "chevron.left.forwardslash.chevron.right"
        case .cache: "bolt"
        case .buildOutput: "hammer"
        }
    }
}
