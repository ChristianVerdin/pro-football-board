import SwiftUI

/// Every open game as a text chip, a way back to the board, and the split layout choice.
struct GameTabStrip: View {
    let canSplit: Bool
    @Environment(Router.self) private var router
    @Environment(BoardStore.self) private var board
    @Environment(\.openWindow) private var openWindow
    @Environment(\.supportsMultipleWindows) private var multipleWindows
    @ScaledMetric(relativeTo: .subheadline) private var row = 36.0
    @ScaledMetric(relativeTo: .subheadline) private var dot = 7.0

    var body: some View {
        let ws = router.workspace.state
        HStack(spacing: 8) {
            Button { router.tab = .board } label: {
                Label("Board", systemImage: "chevron.left").font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 10).frame(minHeight: row)
            }
            .buttonStyle(.plain)
            .foregroundStyle(BoardTheme.gold)
            .accessibilityLabel("Back to the board")
            ScrollViewReader { proxy in
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(ws.open, id: \.self) { id in chip(id, ws: ws).id(id) }
                    }
                    .padding(.vertical, 6)
                }
                .onChange(of: ws.selected, initial: true) { _, id in
                    if let id { withAnimation { proxy.scrollTo(id) } }
                }
            }
            if canSplit && ws.open.count > 1 { layoutPicker(ws) }
        }
        .padding(.horizontal, 8)
        .background(BoardTheme.card)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Open games")
    }

    private func chip(_ id: String, ws: Workspace) -> some View {
        let sheet = router.stores.store(for: id).sheet
        let s = GameSummary.of(id, board: board, sheet: sheet)
        let selected = ws.selected == id
        let onScreen = ws.shown.contains(id)
        return HStack(spacing: 2) {
            Button { router.workspace.focus(id) } label: {
                HStack(spacing: 6) {
                    if s.live { Circle().fill(BoardTheme.green).frame(width: dot, height: dot) }
                    Text(s.title).font(.subheadline.weight(.bold)).lineLimit(1)
                    if !s.detail.isEmpty { Text(s.detail).font(.caption.monospacedDigit()).lineLimit(1).opacity(0.8) }
                }
                .padding(.leading, 12).frame(minHeight: row)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(s.spoken)
            .accessibilityAddTraits(selected ? .isSelected : [])
            Button { router.workspace.close(id) } label: {
                Image(systemName: "xmark").font(.caption.weight(.bold)).frame(width: row * 0.85, height: row).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Close \(s.title.replacingOccurrences(of: " @ ", with: " at "))")
        }
        .foregroundStyle(selected ? Color.black : BoardTheme.text)
        .background(selected ? BoardTheme.gold : BoardTheme.chip, in: Capsule())
        .overlay(Capsule().stroke(onScreen && !selected ? BoardTheme.gold.opacity(0.8) : .clear, lineWidth: 1.5))
        .contextMenu {
            if multipleWindows {
                Button("Open in New Window", systemImage: "macwindow.badge.plus") { openWindow(id: GameWindowScene.id, value: id) }
            }
            Button("Close Game", systemImage: "xmark", role: .destructive) { router.workspace.close(id) }
        }
    }

    private func layoutPicker(_ ws: Workspace) -> some View {
        HStack(spacing: 2) {
            ForEach(1...Workspace.maxPanes, id: \.self) { n in
                Button { router.workspace.setLayout(n) } label: {
                    Image(systemName: Self.symbol(n)).frame(width: row, height: row * 0.9).contentShape(Rectangle())
                        .background(ws.layout == n ? BoardTheme.gold : Color.clear, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                        .foregroundStyle(ws.layout == n ? Color.black : BoardTheme.text)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(n == 1 ? "Show one game" : "Show \(n) games at once")
                .accessibilityAddTraits(ws.layout == n ? .isSelected : [])
            }
        }
        .padding(2)
        .background(BoardTheme.chip, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Split view")
    }

    private static func symbol(_ n: Int) -> String {
        switch n {
        case 1: "rectangle"
        case 2: "rectangle.split.2x1"
        case 3: "rectangle.split.3x1"
        default: "square.grid.2x2"
        }
    }
}
