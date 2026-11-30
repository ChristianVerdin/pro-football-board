import SwiftUI

@main
struct ProFootballBoardApp: App {
    @State private var board = BoardStore()
    @State private var following = FollowStore()
    @State private var zoom = TextZoom()

    var body: some Scene {
        WindowGroup {
            WindowRoot(seed: nil, persistent: true)
                .environment(board)
                .environment(following)
                .environment(zoom)
                .textZoom(zoom)
        }
        .commands { GameCommands(zoom: zoom) }

        // "Open in New Window": its own workspace, seeded with one game, not saved.
        WindowGroup(id: GameWindowScene.id, for: String.self) { $seed in
            WindowRoot(seed: seed, persistent: false)
                .environment(board)
                .environment(following)
                .environment(zoom)
                .textZoom(zoom)
        }
    }
}

/// One window: its own router and workspace over the shared board and follow stores.
private struct WindowRoot: View {
    @State private var router: Router

    init(seed: String?, persistent: Bool) {
        let r = Router(workspace: WorkspaceModel(key: persistent ? WorkspaceModel.primaryKey : nil, deferClaim: true))
        if let seed { r.open(.game(seed)) }
        _router = State(initialValue: r)
    }

    var body: some View {
        RootView()
            .environment(router)
            .focusedSceneValue(\.router, router)
            .onAppear { router.workspace.claimSaving() }
            .onOpenURL { router.open(url: $0) }
    }
}
