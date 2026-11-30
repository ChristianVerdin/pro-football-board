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

    /// `key` nil keeps the workspace in memory only (extra windows).
    init(defaults: UserDefaults = .standard, key: String? = WorkspaceModel.primaryKey) {
        self.defaults = defaults
        self.key = key
        state = key.map { Workspace.restore(from: defaults.data(forKey: $0)) } ?? Workspace()
    }

    private func save() {
        guard let key else { return }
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
