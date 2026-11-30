import SwiftUI

/// One game sheet in the Games tab, with a header when it shares the screen.
struct GamePane: View {
    let id: String
    let index: Int
    let split: Bool
    let focused: Bool
    let state: GameViewState
    @Environment(Router.self) private var router
    @Environment(BoardStore.self) private var board
    @Environment(\.openWindow) private var openWindow
    @Environment(\.supportsMultipleWindows) private var multipleWindows
    @ScaledMetric(relativeTo: .subheadline) private var headerHeight = 38.0
    @ScaledMetric(relativeTo: .subheadline) private var dot = 7.0

    var body: some View {
        let store = router.stores.store(for: id)
        let summary = GameSummary.of(id, board: board, sheet: store.sheet)
        VStack(spacing: 0) {
            if split { header(summary) }
            GameView(store: store, state: state)
        }
        .overlay {
            if split && focused {
                Rectangle().stroke(BoardTheme.gold, lineWidth: 2).allowsHitTesting(false)
            }
        }
        .simultaneousGesture(TapGesture().onEnded { if split { router.workspace.focusPane(index) } })
        .accessibilityElement(children: .contain)
        .accessibilityLabel(split ? "Pane \(index + 1), \(summary.spoken)" : "Game, \(summary.spoken)")
        .accessibilityAddTraits(split && focused ? .isSelected : [])
    }

    private func header(_ summary: GameSummary) -> some View {
        let others = router.workspace.state.open.filter { $0 != id }
        return HStack(spacing: 8) {
            Menu {
                ForEach(others, id: \.self) { other in
                    Button(GameSummary.of(other, board: board, sheet: router.stores.store(for: other).sheet).title) {
                        router.workspace.assign(other, toPane: index)
                    }
                }
                if multipleWindows {
                    Divider()
                    Button("Open in New Window", systemImage: "macwindow.badge.plus") { openWindow(id: GameWindowScene.id, value: id) }
                }
            } label: {
                HStack(spacing: 6) {
                    if summary.live { Circle().fill(BoardTheme.green).frame(width: dot, height: dot) }
                    Text(summary.title).font(.subheadline.weight(.bold)).lineLimit(1)
                    if !summary.detail.isEmpty {
                        Text(summary.detail).font(.footnote.monospacedDigit()).foregroundStyle(BoardTheme.muted).lineLimit(1)
                    }
                    Image(systemName: "chevron.down").font(.caption2).foregroundStyle(BoardTheme.muted)
                }
            }
            .accessibilityLabel("Pane \(index + 1), \(summary.spoken). Switch game")
            Spacer(minLength: 4)
            Button { router.workspace.close(id) } label: {
                Image(systemName: "xmark").font(.footnote.weight(.semibold)).frame(width: headerHeight * 0.85, height: headerHeight * 0.85).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Close \(summary.title.replacingOccurrences(of: " @ ", with: " at "))")
        }
        .padding(.horizontal, 12)
        .frame(minHeight: headerHeight)
        .background(focused ? BoardTheme.card2 : BoardTheme.card)
        .foregroundStyle(BoardTheme.text)
    }
}

enum GameWindowScene {
    static let id = "game-window"
}
