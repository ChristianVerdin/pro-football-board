import CoreGraphics
import Foundation

/// The open games in one window: which are open, which panes show which, and which pane has focus.
/// Pure value logic; `WorkspaceModel` wraps it for the UI and for persistence.
struct Workspace: Equatable, Codable, Sendable {
    static let maxOpen = 8
    static let maxPanes = 4

    /// Tab order.
    private(set) var open: [String] = []
    /// One slot per split pane; a slot is nil only while fewer games are open than panes.
    private(set) var panes: [String?] = [nil]
    private(set) var focused = 0
    /// Least recently used first.
    private(set) var recent: [String] = []

    /// The pane count the user chose, 1 to 4.
    var layout: Int { panes.count }
    /// The game in the focused pane, which is also the selected tab.
    var selected: String? { panes.indices.contains(focused) ? panes[focused] : nil }
    /// Games on screen, in pane order.
    var shown: [String] { panes.compactMap { $0 } }
    /// How many panes are actually on screen: never more than there are open games.
    var visibleCount: Int { shown.count }

    // MARK: Opening and focusing

    /// Opens a game, or focuses it when it is already open. A new game takes the first empty pane, else replaces
    /// the focused pane; the ninth open game closes the least recently used one that is not on screen.
    mutating func openGame(_ id: String) {
        if open.contains(id) { focus(id); return }
        if open.count >= Self.maxOpen { evict() }
        open.append(id)
        if let slot = panes.firstIndex(where: { $0 == nil }) {
            panes[slot] = id
            focused = slot
        } else {
            panes[focused] = id
        }
        touch(id)
    }

    /// Brings an open game on screen: focuses its pane, or shows it in the focused pane.
    mutating func focus(_ id: String) {
        guard open.contains(id) else { return }
        if let slot = panes.firstIndex(of: id) {
            focused = slot
        } else {
            panes[focused] = id
        }
        touch(id)
    }

    mutating func focusPane(_ index: Int) {
        guard panes.indices.contains(index), panes[index] != nil else { return }
        focused = index
        if let id = panes[index] { touch(id) }
    }

    /// Shows an open game in a given pane; if another pane has it, the two swap.
    mutating func assign(_ id: String, toPane index: Int) {
        guard open.contains(id), panes.indices.contains(index) else { return }
        if let other = panes.firstIndex(of: id), other != index { panes.swapAt(other, index) } else { panes[index] = id }
        focused = index
        touch(id)
    }

    mutating func close(_ id: String) {
        guard open.contains(id) else { return }
        let wasShownAt = panes.firstIndex(of: id)
        open.removeAll { $0 == id }
        recent.removeAll { $0 == id }
        for i in panes.indices where panes[i] == id { panes[i] = nil }
        autofill()
        if let slot = wasShownAt, focused == slot { settleFocus() }
        if selected == nil { settleFocus() }
    }

    mutating func closeAll() { self = Workspace() }

    mutating func setLayout(_ count: Int) {
        let n = min(max(count, 1), Self.maxPanes)
        guard n != panes.count else { return }
        let keep = selected
        var next: [String?] = Array(shown.prefix(n))
        if let keep, !next.contains(keep), !next.isEmpty { next[next.count - 1] = keep }
        while next.count < n { next.append(nil) }
        panes = next
        focused = keep.flatMap { next.firstIndex(of: $0) } ?? 0
        autofill()
        if selected == nil { settleFocus() }
    }

    /// Moves the selection through the tab order, wrapping around.
    mutating func cycle(_ step: Int) {
        guard open.count > 1, let current = selected, let at = open.firstIndex(of: current) else { return }
        let n = open.count
        focus(open[((at + step) % n + n) % n])
    }

    // MARK: Restoring

    /// Repairs a decoded workspace: no duplicates, at most eight games, panes only show open games.
    func normalized() -> Workspace {
        var w = self
        var seen = Set<String>()
        w.open = open.filter { !$0.isEmpty && seen.insert($0).inserted }
        if w.open.count > Self.maxOpen { w.open = Array(w.open.prefix(Self.maxOpen)) }
        let ids = Set(w.open)
        var placed = Set<String>()
        var slots = panes.prefix(Self.maxPanes).map { id -> String? in
            guard let id, ids.contains(id), placed.insert(id).inserted else { return nil }
            return id
        }
        if slots.isEmpty { slots = [nil] }
        w.panes = slots
        var order = recent.filter { ids.contains($0) }
        var inOrder = Set<String>()
        order = order.filter { inOrder.insert($0).inserted }
        w.recent = order + w.open.filter { !inOrder.contains($0) }
        w.focused = min(max(focused, 0), slots.count - 1)
        w.autofill()
        if w.selected == nil { w.settleFocus() }
        return w
    }

    static func restore(from data: Data?) -> Workspace {
        guard let data, let decoded = try? JSONDecoder().decode(Workspace.self, from: data) else { return Workspace() }
        return decoded.normalized()
    }

    func encoded() -> Data? { try? JSONEncoder().encode(self) }

    // MARK: Internals

    private mutating func touch(_ id: String) {
        recent.removeAll { $0 == id }
        recent.append(id)
    }

    private mutating func evict() {
        let onScreen = Set(shown)
        let victim = recent.first { open.contains($0) && !onScreen.contains($0) } ?? open.first { !onScreen.contains($0) } ?? open.first
        guard let victim else { return }
        open.removeAll { $0 == victim }
        recent.removeAll { $0 == victim }
        for i in panes.indices where panes[i] == victim { panes[i] = nil }
    }

    /// Empty panes take the most recently used open games that are not on screen.
    private mutating func autofill() {
        for i in panes.indices where panes[i] == nil {
            let onScreen = Set(shown)
            let pick = recent.reversed().first { open.contains($0) && !onScreen.contains($0) }
                ?? open.first { !onScreen.contains($0) }
            guard let pick else { break }
            panes[i] = pick
        }
    }

    private mutating func settleFocus() {
        focused = panes.firstIndex { $0 != nil } ?? 0
    }
}

/// Pane rectangles for a split of `count` games in `size`. Columns when each is at least `minWidth` wide,
/// otherwise a layout that still gives every pane room: rows, a 2x2 grid, or one tall pane beside two stacked.
enum PaneGrid {
    static func frames(count: Int, in size: CGSize, minWidth: CGFloat = 340, gap: CGFloat = 1) -> [CGRect] {
        let n = min(max(count, 1), Workspace.maxPanes)
        func columns(_ k: Int, in r: CGRect) -> [CGRect] {
            let w = (r.width - gap * CGFloat(k - 1)) / CGFloat(k)
            return (0..<k).map { CGRect(x: r.minX + CGFloat($0) * (w + gap), y: r.minY, width: w, height: r.height) }
        }
        func rows(_ k: Int, in r: CGRect) -> [CGRect] {
            let h = (r.height - gap * CGFloat(k - 1)) / CGFloat(k)
            return (0..<k).map { CGRect(x: r.minX, y: r.minY + CGFloat($0) * (h + gap), width: r.width, height: h) }
        }
        let all = CGRect(origin: .zero, size: size)
        func fits(_ k: Int) -> Bool { (size.width - gap * CGFloat(k - 1)) / CGFloat(k) >= minWidth }
        switch n {
        case 1: return [all]
        case 2: return fits(2) ? columns(2, in: all) : rows(2, in: all)
        case 3:
            if fits(3) { return columns(3, in: all) }
            guard fits(2) else { return rows(3, in: all) }
            let halves = columns(2, in: all)
            return [halves[0]] + rows(2, in: halves[1])
        default:
            if fits(4) { return columns(4, in: all) }
            guard fits(2) else { return rows(4, in: all) }
            let top = rows(2, in: all)
            return columns(2, in: top[0]) + columns(2, in: top[1])
        }
    }
}
