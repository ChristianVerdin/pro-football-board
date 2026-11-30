import SwiftUI

extension FocusedValues {
    @Entry var router: Router?
}

/// The Games menu in the Mac menu bar and the iPad shortcut list. Command-plus, minus and 0 are left free.
struct GameCommands: Commands {
    @FocusedValue(\.router) private var router
    @Environment(\.openWindow) private var openWindow
    @Environment(\.supportsMultipleWindows) private var multipleWindows

    private var ws: Workspace? { router?.workspace.state }
    private var hasGames: Bool { !(ws?.open.isEmpty ?? true) }

    var body: some Commands {
        CommandMenu("Games") {
            Button("Close Game") { if let id = ws?.selected { router?.workspace.close(id) } }
                .keyboardShortcut("w", modifiers: .command)
                .disabled(router?.tab != .games || ws?.selected == nil)
            Divider()
            Button("Next Game") { router?.workspace.next() }
                .keyboardShortcut(.tab, modifiers: .control)
                .disabled((ws?.open.count ?? 0) < 2)
            Button("Previous Game") { router?.workspace.previous() }
                .keyboardShortcut(.tab, modifiers: [.control, .shift])
                .disabled((ws?.open.count ?? 0) < 2)
            Button("Next Game Tab") { router?.workspace.next() }
                .keyboardShortcut("]", modifiers: [.command, .shift])
                .disabled((ws?.open.count ?? 0) < 2)
            Button("Previous Game Tab") { router?.workspace.previous() }
                .keyboardShortcut("[", modifiers: [.command, .shift])
                .disabled((ws?.open.count ?? 0) < 2)
            Divider()
            Button("Show Board") { router?.tab = .board }
                .keyboardShortcut("b", modifiers: .command)
                .disabled(router == nil)
            Button("Show Open Games") { router?.tab = .games }
                .keyboardShortcut("g", modifiers: [.command, .shift])
                .disabled(!hasGames)
            Divider()
            Button("One Game") { router?.workspace.setLayout(1) }
                .keyboardShortcut("1", modifiers: [.command, .option])
                .disabled(!hasGames)
            Button("Split Two") { router?.workspace.setLayout(2) }
                .keyboardShortcut("2", modifiers: [.command, .option])
                .disabled(!hasGames)
            Button("Split Three") { router?.workspace.setLayout(3) }
                .keyboardShortcut("3", modifiers: [.command, .option])
                .disabled(!hasGames)
            Button("Split Four") { router?.workspace.setLayout(4) }
                .keyboardShortcut("4", modifiers: [.command, .option])
                .disabled(!hasGames)
            Divider()
            Button("Open Game in New Window") { if let id = ws?.selected { openWindow(id: GameWindowScene.id, value: id) } }
                .keyboardShortcut("n", modifiers: [.command, .shift])
                .disabled(!multipleWindows || ws?.selected == nil)
        }
    }
}
