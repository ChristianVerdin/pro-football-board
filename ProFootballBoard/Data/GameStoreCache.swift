import Foundation
import Observation

/// One GameStore per open game. Only games on screen poll; a hidden game keeps its last sheet so it shows at once
/// when it comes back, and then refreshes.
@Observable @MainActor
final class GameStoreCache {
    @ObservationIgnored private var stores: [String: GameStore] = [:]
    @ObservationIgnored private let make: (String) -> GameStore

    init(make: @escaping (String) -> GameStore = { GameStore(gameID: $0) }) { self.make = make }

    func store(for id: String) -> GameStore {
        if let s = stores[id] { return s }
        let s = make(id)
        stores[id] = s
        return s
    }

    /// Polls exactly `visible`, and drops stores for games that are no longer open.
    func sync(visible: Set<String>, open: [String]) {
        let keep = Set(open)
        for (id, s) in stores {
            if !keep.contains(id) {
                s.stop()
                stores[id] = nil
            } else if !visible.contains(id) {
                s.stop()
            }
        }
        for id in visible where keep.contains(id) { store(for: id).start() }
    }

    func stopAll() { for s in stores.values { s.stop() } }
}
