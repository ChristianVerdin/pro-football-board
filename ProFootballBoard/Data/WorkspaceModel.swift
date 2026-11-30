import Foundation
import Observation

/// One window's open games. Saves the open set and selection (game ids only) when it has a key.
@Observable @MainActor
final class WorkspaceModel {
    static let primaryKey = "pfb.workspace.v1"

    private(set) var state: Workspace {
        didSet { if state != oldValue { save() } }
    }
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let key: String?
    @ObservationIgnored private var writes: Bool

    /// The live model that owns each saved key, so only one window writes it.
    private static var owners: [String: WeakModel] = [:]
    private struct WeakModel { weak var model: WorkspaceModel? }

    /// `key` nil keeps the workspace in memory only (extra windows). With `deferClaim`, the model reads the
    /// saved state but writes it only after `claimSaving()` succeeds, so a second window never overwrites the first.
    init(defaults: UserDefaults = .standard, key: String? = WorkspaceModel.primaryKey, deferClaim: Bool = false) {
        self.defaults = defaults
        self.key = key
        writes = key != nil && !deferClaim
        state = key.map { Workspace.restore(from: defaults.data(forKey: $0)) } ?? Workspace()
        if writes, let key { Self.owners[key] = WeakModel(model: self) }
    }

    /// Takes over saving when no other live window holds the key; otherwise drops the copied state and stays in memory.
    func claimSaving() {
        guard let key, !writes else { return }
        if Self.owners[key]?.model == nil {
            Self.owners[key] = WeakModel(model: self)
            writes = true
        } else {
            state = Workspace()
        }
    }

    private func save() {
        guard writes, let key else { return }
        if let data = state.encoded() { defaults.set(data, forKey: key) }
    }

    func open(_ id: String) { state.openGame(id) }
    func focus(_ id: String) { state.focus(id) }
    func focusPane(_ index: Int) { state.focusPane(index) }
    func assign(_ id: String, toPane index: Int) { state.assign(id, toPane: index) }
    func close(_ id: String) { state.close(id) }
    func setLayout(_ count: Int) { state.setLayout(count) }
    func next() { state.cycle(1) }
    func previous() { state.cycle(-1) }
}
