# Code Atlas

A native macOS SwiftUI workspace for arranging code projects, associating them with source folders, creating project files, inspecting storage, and safely clearing known regenerable artifacts.

## What it does

- Adds **source locations** through the standard Finder folder picker—such as `Code`, `Projects`, or `Codex`—then discovers recognizable projects inside them.
- Keeps discovered projects grouped under their source location and detects common technology markers such as Git, Node, Python, Swift, Xcode, Rust, Go, Java, and more.
- Lets you create a new project folder in a selected source location, or add an independent project folder.
- Keeps unassigned source folders and files visible until you explicitly associate a folder with a project.
- Separates active work from inactive/archive projects on the Project Dashboard.
- Provides a file panel for each project, with safe creation of files and folders using relative paths.
- Persists a security-scoped bookmark to that selected folder.
- Scans only within the associated project folder.
- Identifies common cleanup targets: `node_modules`, `.venv`, Python caches, `.turbo`, `.next/cache`, `build`, `dist`, and `target`.
- Moves selected targets to Trash; it never permanently deletes content.

## Build

Requires macOS 14+ and Xcode 15+.

1. Open `ProjectJanitor.xcodeproj` in Xcode.
2. Select your team under *Signing & Capabilities* (or run unsigned locally).
3. Run the **ProjectJanitor** scheme.

The project folder and scheme are still named `ProjectJanitor`; the app itself is called Code Atlas.

> Note: discovery and cleanup are intentionally conservative. Rules are explicit rather than guessing that an unfamiliar folder is a project or disposable.

## License

MIT. See [LICENSE](LICENSE).
