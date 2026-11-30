import Observation
import SwiftUI

/// Per-game view state that outlives the view: a game keeps its tab, play filter and open drives while it is hidden.
@Observable @MainActor
final class GameViewState {
    var picked: GameTab?
    var filter: PlayFilter = .all
    var expanded: [String: Bool] = [:]
}

@MainActor
final class GameViewStates {
    private var states: [String: GameViewState] = [:]

    func state(for id: String) -> GameViewState {
        if let s = states[id] { return s }
        let s = GameViewState()
        states[id] = s
        return s
    }

    func prune(keeping open: [String]) { states = states.filter { open.contains($0.key) } }
}

/// One game's sheet, embeddable in a pane or a tab: no navigation chrome of its own. The window that hosts it
/// starts and stops the store's polling, so only games on screen poll.
struct GameView: View {
    let store: GameStore
    @Bindable var state: GameViewState

    var body: some View {
        content
            .background(Color(.systemBackground))
    }

    @ViewBuilder private var content: some View {
        if let sheet = store.sheet {
            loaded(sheet)
        } else if store.error != nil {
            ContentUnavailableView {
                Label("Couldn't load the game", systemImage: "wifi.exclamationmark")
            } description: {
                Text(store.error?.isPermanent == true ? "The board has no game with that id." : "Check your connection and try again.")
            } actions: {
                Button("Retry") { Task { await store.refresh() } }.buttonStyle(.borderedProminent)
            }
        } else {
            ProgressView("Loading game").frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func loaded(_ sheet: GameSheet) -> some View {
        let tab = state.picked ?? sheet.defaultTab
        return ScrollView {
            VStack(spacing: 12) {
                GameHeader(sheet: sheet)
                notices(sheet)
                if sheet.phase == .pre {
                    SheetEmpty(text: sheet.isProBowl
                        ? "The Pro Bowl has no drive or win probability detail here. Play-by-play opens at kickoff."
                        : "Play-by-play opens at kickoff.")
                } else {
                    tabBody(tab, sheet)
                }
                footer
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 24)
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            if sheet.phase != .pre {
                TabBar(selection: Binding(get: { tab }, set: { state.picked = $0 }))
                    .padding(.horizontal, 12)
                    .background(Color(.systemBackground))
            }
        }
        .refreshable { await store.refresh() }
        .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
    }

    @ViewBuilder private func notices(_ sheet: GameSheet) -> some View {
        if sheet.stale { Notice(text: "Showing saved data.") }
        if store.error != nil { Notice(text: "Update failed, retrying.") }
    }

    @ViewBuilder private func tabBody(_ tab: GameTab, _ sheet: GameSheet) -> some View {
        let empty = sheet.drives.isEmpty && sheet.scoring.isEmpty && sheet.winProb.points.isEmpty && sheet.box.isEmpty
        if sheet.isOffGame || (empty && sheet.isProBowl) {
            SheetEmpty(text: sheet.isOffGame ? "This game is \(sheet.statusText.lowercased())." : "No play-by-play detail for the Pro Bowl.")
        } else {
            switch tab {
            case .drives: DrivesTab(sheet: sheet, expanded: $state.expanded)
            case .plays: PlaysTab(sheet: sheet, filter: $state.filter)
            case .winProb: WinProbTab(sheet: sheet)
            case .scoring: ScoringTab(sheet: sheet)
            case .box: BoxTab(sheet: sheet)
            case .leaders: LeadersTab(sheet: sheet)
            }
        }
    }

    private var footer: some View {
        VStack(spacing: 2) {
            Text("Scores and play data via ESPN.")
            if let t = store.lastUpdated { Text("Updated \(Chicago.time(t))") }
        }
        .font(.caption2).foregroundStyle(.secondary)
        .padding(.top, 8)
    }
}

private struct TabBar: View {
    @Binding var selection: GameTab

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 4) {
                    ForEach(GameTab.allCases) { tab in
                        Button { selection = tab } label: {
                            Text(tab.title)
                                .font(.subheadline.weight(.semibold))
                                .padding(.horizontal, 14).padding(.vertical, 8)
                                .background(selection == tab ? Color.accentColor : Color.clear, in: Capsule())
                                .foregroundStyle(selection == tab ? Color.black : Color.primary)
                        }
                        .buttonStyle(.plain)
                        .id(tab)
                        .accessibilityAddTraits(selection == tab ? .isSelected : [])
                    }
                }
                .padding(4)
            }
            .background(RGB.card.color, in: Capsule())
            .padding(.vertical, 4)
            .onChange(of: selection) { _, new in withAnimation { proxy.scrollTo(new, anchor: .center) } }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Game detail")
    }
}

private struct Notice: View {
    let text: String

    var body: some View {
        Text(text).font(.footnote).foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isStaticText)
    }
}
