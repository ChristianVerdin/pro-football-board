import StoreKit
import SwiftUI

struct RootView: View {
    @Environment(BoardStore.self) private var board
    @Environment(Router.self) private var router
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.requestReview) private var requestReview
    @State private var askingForReview = false
    @State private var sceneID = UUID()

    /// A rating ask is polite only on a quiet board: no live game, no game sheet open, no error showing.
    private func askForReview() {
        guard !askingForReview, ReviewPrompt.shared.shouldAsk() else { return }
        askingForReview = true
        Task {
            defer { askingForReview = false }
            try? await Task.sleep(for: .seconds(8))   // let the board load first
            guard scenePhase == .active, router.gameID == nil, board.liveCount == 0, board.error == nil,
                  board.lastUpdated != nil else { return }
            ReviewPrompt.shared.markAsked()
            requestReview()
        }
    }

    var body: some View {
        @Bindable var router = router
        TabView(selection: $router.tab) {
            BoardView(filter: .all)
                .tabItem { Label("Board", systemImage: "sportscourt") }
                .tag(AppTab.board)
            BoardView(filter: .live)
                .tabItem { Label("Live", systemImage: "dot.radiowaves.left.and.right") }
                .tag(AppTab.live)
            BoardView(filter: .following)
                .tabItem { Label("Following", systemImage: "star") }
                .tag(AppTab.following)
            GamesView()
                .tabItem { Label("Games", systemImage: "rectangle.split.2x1") }
                .badge(router.workspace.state.open.count)
                .tag(AppTab.games)
            AboutView()
                .tabItem { Label("About", systemImage: "info.circle") }
                .tag(AppTab.about)
        }
        .onChange(of: scenePhase, initial: true) { _, phase in
            board.setActive(phase != .background, scene: sceneID)
            if phase == .active { askForReview() }
        }
    }
}
