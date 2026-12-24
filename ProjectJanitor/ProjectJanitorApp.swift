import SwiftUI

@main
struct ProjectJanitorApp: App {
    @StateObject private var store = ProjectStore()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(store)
        }
        .commands {
            CommandGroup(after: .newItem) {
                Button("Add Source Folder…") {
                    store.requestAddSource()
                }
                .keyboardShortcut("o", modifiers: [.command])
                Button("Add Project Folder…") { store.requestAddProject() }
            }
        }
    }
}
