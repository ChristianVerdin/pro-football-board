import Foundation

/// The short text a tab or pane header shows for a game.
struct GameSummary: Equatable {
    var title: String
    var detail: String
    var live: Bool

    var spoken: String {
        let t = title.replacingOccurrences(of: " @ ", with: " at ")
        return detail.isEmpty ? t : "\(t), \(detail)"
    }

    /// The board's row wins while it has the game; the sheet covers games the board no longer lists.
    @MainActor
    static func of(_ id: String, board: BoardStore, sheet: GameSheet?) -> GameSummary {
        if let g = board.game(id: id) {
            var detail = g.kickoffText
            if g.state != .pre, let a = g.away?.score, let h = g.home?.score {
                detail = "\(a)-\(h)"
                if let info = StateInfo(g) { detail += " \u{00B7} " + (info.text.isEmpty ? info.pill : info.text) }
            }
            return GameSummary(title: g.matchup, detail: detail, live: g.isLive)
        }
        if let s = sheet {
            let t = s.totals
            let detail = s.phase == .pre ? "" : "\(t.away)-\(t.home) \u{00B7} \(s.statusText)"
            return GameSummary(title: "\(s.awayAbbr) @ \(s.homeAbbr)", detail: detail, live: s.phase == .live)
        }
        return GameSummary(title: "Game", detail: "Loading", live: false)
    }
}
