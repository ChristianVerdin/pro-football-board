import SwiftUI

/// The Games tab: a strip of open games and, below it, one full game sheet or a split of several.
struct GamesView: View {
    @Environment(Router.self) private var router
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var states = GameViewStates()
    @ScaledMetric private var paneMin = 340.0

    static let splitMinWidth: CGFloat = 600

    var body: some View {
        let ws = router.workspace.state
        VStack(spacing: 0) {
            GameTabStrip(canSplit: canSplit)
            Divider().overlay(BoardTheme.line)
            GeometryReader { geo in
                let split = canSplit && geo.size.width >= Self.splitMinWidth && ws.visibleCount > 1
                let ids = split ? ws.shown : (ws.selected.map { [$0] } ?? [])
                Group {
                    if ws.open.isEmpty {
                        empty
                    } else if split {
                        splitPanes(ws, size: geo.size)
                    } else if let id = ws.selected {
                        GamePane(id: id, index: ws.focused, split: false, focused: true, state: states.state(for: id))
                    }
                }
                .frame(width: geo.size.width, height: geo.size.height)
                .onChange(of: PollKey(ids: ids, active: router.tab == .games && scenePhase != .background), initial: true) { _, key in
                    router.stores.sync(visible: key.active ? Set(key.ids) : [], open: ws.open)
                }
                .onChange(of: ws.open) { _, open in
                    states.prune(keeping: open)
                    router.stores.sync(visible: router.tab == .games && scenePhase != .background ? Set(ids) : [], open: open)
                }
            }
        }
        .background(BoardTheme.bg.ignoresSafeArea())
    }

    /// At accessibility text sizes the panes would be too short to read, so the selected game takes the screen
    /// (the tab strip stays, and the split returns when the text gets smaller).
    private var canSplit: Bool { sizeClass != .compact && !typeSize.isAccessibilitySize }

    private struct PollKey: Equatable {
        var ids: [String]
        var active: Bool
    }

    private func splitPanes(_ ws: Workspace, size: CGSize) -> some View {
        let shown = ws.panes.enumerated().compactMap { i, id in id.map { (index: i, id: $0) } }
        let frames = PaneGrid.frames(count: shown.count, in: size, minWidth: paneMin)
        return ZStack(alignment: .topLeading) {
            ForEach(Array(shown.enumerated()), id: \.element.id) { n, pane in
                GamePane(id: pane.id, index: pane.index, split: true, focused: ws.focused == pane.index,
                         state: states.state(for: pane.id))
                    .frame(width: frames[n].width, height: frames[n].height)
                    .offset(x: frames[n].minX, y: frames[n].minY)
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .background(BoardTheme.line)
    }

    private var empty: some View {
        ContentUnavailableView {
            Label("No open games", systemImage: "sportscourt")
        } description: {
            Text("Choose a game on the board to open it here. Open several to switch between them or split the screen.")
        } actions: {
            Button("Show Board") { router.tab = .board }.buttonStyle(.borderedProminent)
        }
    }
}
