import SwiftUI

@main
struct ProFootballBoardApp: App {
    @State private var board = BoardStore()
    @State private var following = FollowStore()
    @State private var zoom = TextZoom()

    var body: some Scene {
        WindowGroup {
            WindowRoot()
                .environment(board)
                .environment(following)
                .environment(zoom)
                .textZoom(zoom)
        }
        .commands { GameCommands(zoom: zoom) }
    }
}

/// One window: its own router and workspace over the shared board and follow stores.
private struct WindowRoot: View {
    @State private var router: Router

    init() {
        _router = State(initialValue: Router(workspace: WorkspaceModel(deferClaim: true)))
    }

    var body: some View {
        RootView()
            .environment(router)
            .focusedSceneValue(\.router, router)
            .onAppear { router.workspace.claimSaving() }
            .onOpenURL { router.open(url: $0) }
    }
}
