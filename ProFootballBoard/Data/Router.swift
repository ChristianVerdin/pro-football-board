import Foundation
import Observation

/// One window's navigation: which tab is selected and its open games. Deep links, shortcuts, intents and the board
/// all go through `open`; a game always opens in the Games tab.
@Observable @MainActor
final class Router {
    var tab: AppTab = .board
    let workspace: WorkspaceModel
    let stores = GameStoreCache()

    init(workspace: WorkspaceModel = WorkspaceModel()) {
        self.workspace = workspace
    }

    /// The game on screen in the focused pane, nil outside the Games tab.
    var gameID: String? { tab == .games ? workspace.state.selected : nil }

    func open(_ route: Route) {
        switch route {
        case .tab(let t):
            tab = t
        case .game(let id):
            workspace.open(id)
            tab = .games
        }
    }

    @discardableResult
    func open(url: URL) -> Bool {
        guard let route = Route(url: url) else { return false }
        open(route)
        return true
    }
}
