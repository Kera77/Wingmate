import SwiftUI

/// A saved command of the Terminal's lightning menu (spec TE-14).
struct TerminalCommand: Codable, Identifiable, Equatable, Sendable {
    var id = UUID()
    var name: String
    var command: String
    /// Runs there when set: `cd 'folder' && command`.
    var folder: String = ""

    var title: String { name.isEmpty ? command : name }

    /// The line sent to the shell.
    var line: String {
        let folder = folder.trimmingCharacters(in: .whitespaces)
        guard !folder.isEmpty else { return command }
        let path = (folder as NSString).expandingTildeInPath
        return "cd \(TerminalPaths.quoted([path])) && \(command)"
    }

    private static let key = "terminalCommands"

    static func load(from defaults: UserDefaults) -> [TerminalCommand] {
        guard let data = defaults.data(forKey: key) else { return [] }
        return (try? JSONDecoder().decode([TerminalCommand].self, from: data)) ?? []
    }

    static func save(_ commands: [TerminalCommand], to defaults: UserDefaults) {
        defaults.set(try? JSONEncoder().encode(commands), forKey: key)
    }
}

/// Settings › Modules › Terminal: the saved commands (spec TE-14).
struct TerminalCommandsEditor: View {
    @Bindable var store: TerminalStore

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Saved commands").font(.callout.weight(.semibold))
            ForEach($store.commands) { $command in
                HStack(spacing: 6) {
                    TextField("Name", text: $command.name, prompt: Text("Name"))
                        .frame(width: 90)
                    TextField("Command", text: $command.command, prompt: Text("e.g. npm run dev"))
                    TextField("Folder", text: $command.folder, prompt: Text("Folder (optional)"))
                        .frame(width: 120)
                    Button {
                        store.commands.removeAll { $0.id == command.id }
                    } label: {
                        Image(systemName: "minus.circle")
                    }
                    .buttonStyle(.borderless)
                    .help("Remove this command")
                    .accessibilityLabel("Remove \(command.title)")
                }
                .textFieldStyle(.roundedBorder)
                .labelsHidden()
            }
            Button("Add Command") { store.commands.append(TerminalCommand(name: "", command: "")) }
            Text("The lightning button in the Terminal runs them in the shown tab; with a folder, there.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}
