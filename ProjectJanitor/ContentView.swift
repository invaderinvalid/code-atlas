import SwiftUI

private enum SidebarItem: Hashable { case dashboard, source(UUID), project(UUID) }

struct ContentView: View {
    @EnvironmentObject private var store: ProjectStore
    @State private var selection: SidebarItem?
    @State private var showingCleaner = false
    @State private var projectToRename: Project?
    @State private var proposedName = ""
    @State private var newProjectSource: SourceLocation?
    @State private var newProjectName = ""

    private var selectedProject: Project? {
        guard case let .project(id) = selection else { return nil }
        return store.projects.first { $0.id == id }
    }
    private var selectedSource: SourceLocation? {
        guard case let .source(id) = selection else { return nil }
        return store.sources.first { $0.id == id }
    }

    var body: some View {
        NavigationSplitView {
            List(selection: $selection) {
                Section {
                    Label("Project Dashboard", systemImage: "rectangle.3.group.fill")
                        .tag(SidebarItem.dashboard)
                }
                Section("Source Locations") {
                    ForEach(store.sources) { source in
                        sourceRow(source)
                        ForEach(store.projects(in: source)) { project in
                            projectRow(project)
                                .padding(.leading, 22)
                        }
                    }
                }
                Section("Independent Projects") {
                    ForEach(store.projects.filter { $0.sourceID == nil }) { project in projectRow(project) }
                }
            }
            .overlay {
                if store.sources.isEmpty && store.projects.isEmpty {
                    ContentUnavailableView("Set Up Your Workspace", systemImage: "square.grid.2x2", description: Text("Add a source folder such as Code or Codex to discover and arrange its projects."))
                }
            }
            .navigationTitle("Workspace")
            .listStyle(.sidebar)
            .scrollIndicators(.automatic)
            .toolbar {
                Button { store.requestAddSource() } label: { Label("Add Source", systemImage: "externaldrive.badge.plus") }
                Button { store.requestAddProject() } label: { Label("Add Project", systemImage: "plus") }
            }
        } detail: {
            if let project = selectedProject {
                ProjectDetail(project: project, openCleaner: { showingCleaner = true })
            } else if let source = selectedSource {
                SourceDetail(source: source, newProject: { newProjectSource = source })
            } else if selection == .dashboard {
                ProjectDashboard()
            } else {
                ProjectDashboard()
            }
        }
        .frame(minWidth: 860, minHeight: 560)
        .sheet(isPresented: $showingCleaner) { if let project = selectedProject { CleanerView(project: project) } }
        .alert("Project Janitor", isPresented: Binding(get: { store.errorMessage != nil }, set: { if !$0 { store.errorMessage = nil } })) {
            Button("OK", role: .cancel) { store.errorMessage = nil }
        } message: { Text(store.errorMessage ?? "") }
        .alert("Rename Project", isPresented: Binding(get: { projectToRename != nil }, set: { if !$0 { projectToRename = nil } })) {
            TextField("Project name", text: $proposedName)
            Button("Cancel", role: .cancel) { projectToRename = nil }
            Button("Save") { if let project = projectToRename, !proposedName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { store.rename(project, to: proposedName) }; projectToRename = nil }
        }
        .alert("New Project", isPresented: Binding(get: { newProjectSource != nil }, set: { if !$0 { newProjectSource = nil } })) {
            TextField("Folder name", text: $newProjectName)
            Button("Cancel", role: .cancel) { newProjectSource = nil }
            Button("Create") { if let source = newProjectSource { store.createProject(named: newProjectName, in: source) }; newProjectName = ""; newProjectSource = nil }
        } message: { Text("Creates a project folder in \(newProjectSource?.name ?? "this source").") }
    }

    @ViewBuilder private func projectRow(_ project: Project) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(project.name)
            Text(project.technologies.isEmpty ? "Project folder" : project.technologies.joined(separator: " · "))
                .font(.caption).foregroundStyle(.secondary)
        }
        .tag(SidebarItem.project(project.id))
        .contextMenu {
            Button("Scan Storage") { store.scan(project) }
            Button("Rename…") { projectToRename = project; proposedName = project.name }
            Divider()
            Button("Remove Project", role: .destructive) { store.remove(project) }
        }
    }

    @ViewBuilder private func sourceRow(_ source: SourceLocation) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "externaldrive.fill")
                .foregroundStyle(.tint)
            VStack(alignment: .leading, spacing: 2) {
                Text(source.name)
                Text("\(store.projects(in: source).count) projects")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .tag(SidebarItem.source(source.id))
        .contextMenu {
            Button("Discover Projects") { store.scan(source) }
            Button("New Project…") { newProjectSource = source }
            Divider()
            Button("Remove Source", role: .destructive) { store.remove(source) }
        }
    }
}

private struct SourceDetail: View {
    @EnvironmentObject private var store: ProjectStore
    let source: SourceLocation
    let newProject: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 7) {
                    Text(source.name).font(.largeTitle.bold())
                    if let url = store.url(for: source) { Text(url.path).font(.callout).foregroundStyle(.secondary).textSelection(.enabled) }
                    Text("A source location is a folder whose projects are organized here.").foregroundStyle(.secondary)
                }
                Spacer()
                Button("Discover Projects", systemImage: "magnifyingglass") { store.scan(source) }.disabled(store.isScanning)
                Button("Associate Folder…", systemImage: "link.badge.plus") { store.requestAssociateProject(with: source) }
                Button("New Project", systemImage: "plus") { newProject() }.buttonStyle(.borderedProminent)
            }
            let projects = store.projects(in: source)
            StorageMetric(title: "Projects found", value: "\(projects.count)", icon: "square.grid.2x2")
                .frame(maxWidth: 190)
            GroupBox("Projects in this source") {
                if projects.isEmpty {
                    ContentUnavailableView("No projects yet", systemImage: "folder.badge.questionmark", description: Text("Discover existing projects, or create one here."))
                        .frame(maxWidth: .infinity).padding()
                } else {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(projects) { project in
                            HStack {
                                Image(systemName: "folder.fill").foregroundStyle(.tint)
                                VStack(alignment: .leading) {
                                    Text(project.name)
                                    Text(project.technologies.isEmpty ? "Project folder" : project.technologies.joined(separator: " · ")).font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                if let scan = project.lastScan { Text(scan.totalBytes.formatted(.byteCount(style: .file))).foregroundStyle(.secondary) }
                            }.padding(.vertical, 8)
                            if project.id != projects.last?.id { Divider() }
                        }
                    }.padding(.horizontal, 6)
                }
            }
            SourceFiles(source: source)
                Spacer()
            }.padding(32)
        }
    }
}

private struct ProjectDetail: View {
    @EnvironmentObject private var store: ProjectStore
    let project: Project
    let openCleaner: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 7) {
                        Text(project.name).font(.largeTitle.bold())
                        if let source = store.source(for: project) { Label("Organized in \(source.name)", systemImage: "externaldrive.fill").foregroundStyle(.secondary) }
                        if let url = store.url(for: project) { Text(url.path).font(.callout).foregroundStyle(.secondary).textSelection(.enabled) }
                        if !project.technologies.isEmpty { Text(project.technologies.joined(separator: "  ·  ")).font(.caption.weight(.medium)).foregroundStyle(.tint) }
                    }
                    Spacer()
                    Button(project.isActive ? "Mark Inactive" : "Mark Active", systemImage: project.isActive ? "archivebox" : "play.fill") {
                        store.setActive(!project.isActive, for: project)
                    }
                    Button("Scan Storage", systemImage: "arrow.clockwise") { store.scan(project) }.disabled(store.isScanning)
                }
                ProjectFiles(project: project)
                if let scan = project.lastScan {
                    HStack(spacing: 14) {
                        StorageMetric(title: "Project storage", value: scan.totalBytes.formatted(.byteCount(style: .file)), icon: "internaldrive")
                        StorageMetric(title: "Safe to reclaim", value: scan.reclaimableBytes.formatted(.byteCount(style: .file)), icon: "leaf")
                        StorageMetric(title: "Cleanup locations", value: "\(scan.cleanupItems.count)", icon: "folder.badge.minus")
                    }
                    HStack {
                        Text("Cleanup is optional—selected regenerable files are moved to Trash.").font(.callout).foregroundStyle(.secondary)
                        Spacer()
                        Button("Review Cleanup…") { openCleaner() }.disabled(scan.cleanupItems.isEmpty)
                    }
                }
            }.padding(32)
        }
    }
}

private struct ProjectDashboard: View {
    @EnvironmentObject private var store: ProjectStore

    private var active: [Project] { store.projects.filter(\.isActive).sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending } }
    private var inactive: [Project] { store.projects.filter { !$0.isActive }.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                Text("Project Dashboard").font(.largeTitle.bold())
                Text("Keep current work visible and archive projects without losing their folder association.").foregroundStyle(.secondary)
                HStack(spacing: 14) {
                    StorageMetric(title: "Active projects", value: "\(active.count)", icon: "play.circle.fill")
                    StorageMetric(title: "Inactive projects", value: "\(inactive.count)", icon: "archivebox.fill")
                    StorageMetric(title: "Source locations", value: "\(store.sources.count)", icon: "externaldrive.fill")
                }
                ProjectDashboardSection(title: "Active", projects: active, empty: "Mark a project active when you are currently working on it.")
                ProjectDashboardSection(title: "Inactive", projects: inactive, empty: "Inactive projects remain associated and can be made active again at any time.")
            }.padding(32)
        }
    }
}

private struct ProjectDashboardSection: View {
    @EnvironmentObject private var store: ProjectStore
    let title: String
    let projects: [Project]
    let empty: String

    var body: some View {
        GroupBox(title) {
            if projects.isEmpty {
                Text(empty).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading).padding(6)
            } else {
                VStack(spacing: 0) {
                    ForEach(projects) { project in
                        HStack {
                            Image(systemName: project.isActive ? "play.circle.fill" : "archivebox.fill").foregroundStyle(project.isActive ? .green : .secondary)
                            VStack(alignment: .leading) {
                                Text(project.name)
                                Text(store.source(for: project)?.name ?? "Independent project").font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button(project.isActive ? "Make Inactive" : "Make Active") { store.setActive(!project.isActive, for: project) }
                        }.padding(.vertical, 8)
                        if project.id != projects.last?.id { Divider() }
                    }
                }.padding(.horizontal, 6)
            }
        }
    }
}

struct StorageMetric: View {
    let title: String; let value: String; let icon: String
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: icon).foregroundStyle(.tint)
            Text(value).font(.title2.bold())
            Text(title).font(.caption).foregroundStyle(.secondary)
        }.frame(maxWidth: .infinity, alignment: .leading).padding().background(.quaternary, in: RoundedRectangle(cornerRadius: 12))
    }
}
