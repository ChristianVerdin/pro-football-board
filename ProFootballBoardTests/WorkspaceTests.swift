import XCTest

final class WorkspaceTests: XCTestCase {
    private func ids(_ n: Int) -> [String] { (1...n).map { "40100000\($0)" } }

    private func opened(_ list: [String], layout: Int = 1) -> Workspace {
        var w = Workspace()
        w.setLayout(layout)
        for id in list { w.openGame(id) }
        return w
    }

    func testOpenFocusesAndDoesNotDuplicate() {
        var w = opened(["a", "b"])
        XCTAssertEqual(w.open, ["a", "b"])
        XCTAssertEqual(w.selected, "b")
        w.openGame("a")
        XCTAssertEqual(w.open, ["a", "b"])
        XCTAssertEqual(w.selected, "a")
    }

    func testCapEvictsLeastRecentlyUsedOffScreen() {
        var w = opened(ids(8))
        w.focus("401000001")
        w.openGame("extra")
        XCTAssertEqual(w.open.count, 8)
        XCTAssertFalse(w.open.contains("401000002"), "the least recently used game closes")
        XCTAssertTrue(w.open.contains("401000001"))
        XCTAssertEqual(w.selected, "extra")
    }

    func testCapNeverEvictsAGameOnScreen() {
        var w = opened(ids(8), layout: 4)
        let onScreen = Set(w.shown)
        XCTAssertEqual(onScreen.count, 4)
        w.openGame("extra")
        XCTAssertEqual(w.open.count, 8)
        XCTAssertTrue(onScreen.subtracting([w.shown[w.focused]]).isSubset(of: Set(w.open)))
        XCTAssertTrue(w.open.contains("extra"))
    }

    func testFocusShowsHiddenGameInFocusedPane() {
        var w = opened(["a", "b", "c"], layout: 2)
        XCTAssertEqual(w.shown.count, 2)
        let hidden = ["a", "b", "c"].first { !w.shown.contains($0) }!
        let at = w.focused
        w.focus(hidden)
        XCTAssertEqual(w.panes[at], hidden)
        XCTAssertEqual(w.open.count, 3)
    }

    func testOpeningWhileSplitFillsEmptyPaneThenReplacesFocused() {
        var w = Workspace()
        w.setLayout(3)
        w.openGame("a")
        XCTAssertEqual(w.panes, ["a", nil, nil])
        w.openGame("b")
        w.openGame("c")
        XCTAssertEqual(w.panes, ["a", "b", "c"])
        w.focusPane(1)
        w.openGame("d")
        XCTAssertEqual(w.panes, ["a", "d", "c"])
        XCTAssertEqual(w.open, ["a", "b", "c", "d"])
    }

    func testCloseRefillsPaneAndMovesFocus() {
        var w = opened(["a", "b", "c"], layout: 2)
        let victim = w.selected!
        w.close(victim)
        XCTAssertFalse(w.open.contains(victim))
        XCTAssertEqual(w.shown.count, 2)
        XCTAssertNotNil(w.selected)
        w.close(w.shown[0]); w.close(w.shown[0])
        XCTAssertTrue(w.open.isEmpty)
        XCTAssertNil(w.selected)
    }

    func testSetLayoutKeepsSelectedAndFills() {
        var w = opened(["a", "b", "c", "d"], layout: 4)
        w.focus("b")
        w.setLayout(2)
        XCTAssertEqual(w.layout, 2)
        XCTAssertEqual(w.selected, "b")
        w.setLayout(9)
        XCTAssertEqual(w.layout, 4)
        XCTAssertEqual(Set(w.shown), ["a", "b", "c", "d"])
        w.setLayout(1)
        XCTAssertEqual(w.shown, ["b"])
    }

    func testFewerGamesThanPanes() {
        var w = opened(["a"], layout: 4)
        XCTAssertEqual(w.visibleCount, 1)
        w.openGame("b")
        XCTAssertEqual(w.visibleCount, 2)
    }

    func testAssignSwapsWhenShownElsewhere() {
        var w = opened(["a", "b", "c"], layout: 3)
        let before = w.panes
        w.assign(before[2]!, toPane: 0)
        XCTAssertEqual(w.panes[0], before[2])
        XCTAssertEqual(w.panes[2], before[0])
        XCTAssertEqual(w.focused, 0)
    }

    func testCycleWraps() {
        var w = opened(["a", "b", "c"])
        w.focus("a")
        w.cycle(-1)
        XCTAssertEqual(w.selected, "c")
        w.cycle(1)
        XCTAssertEqual(w.selected, "a")
        w.cycle(1)
        XCTAssertEqual(w.selected, "b")
    }

    func testRestoreRoundTripAndRepair() throws {
        let w = opened(["a", "b", "c"], layout: 2)
        XCTAssertEqual(Workspace.restore(from: w.encoded()), w)
        XCTAssertEqual(Workspace.restore(from: Data("nonsense".utf8)), Workspace())
        let bad = #"{"open":["a","a","b",""],"panes":["zzz","b","b",null,null],"focused":9,"recent":["q","b"]}"#
        let r = Workspace.restore(from: Data(bad.utf8))
        XCTAssertEqual(r.open, ["a", "b"])
        XCTAssertEqual(r.layout, 4)
        XCTAssertEqual(Set(r.shown), ["a", "b"])
        XCTAssertNotNil(r.selected)
        let many = #"{"open":["1","2","3","4","5","6","7","8","9","10"],"panes":[null],"focused":0,"recent":[]}"#
        XCTAssertEqual(Workspace.restore(from: Data(many.utf8)).open.count, Workspace.maxOpen)
    }

    func testPaneGrid() {
        let wide = PaneGrid.frames(count: 2, in: CGSize(width: 1000, height: 700))
        XCTAssertEqual(wide.count, 2)
        XCTAssertEqual(wide[0].minY, wide[1].minY)
        let four = PaneGrid.frames(count: 4, in: CGSize(width: 1000, height: 700))
        XCTAssertEqual(Set(four.map(\.minY)).count, 2, "2x2 when four columns do not fit")
        let fourWide = PaneGrid.frames(count: 4, in: CGSize(width: 1500, height: 700))
        XCTAssertEqual(Set(fourWide.map(\.minY)).count, 1)
        let three = PaneGrid.frames(count: 3, in: CGSize(width: 800, height: 900))
        XCTAssertEqual(three[0].height, 900)
        XCTAssertEqual(three[1].minX, three[2].minX)
        for f in four + three + wide { XCTAssertGreaterThan(f.width, 0); XCTAssertGreaterThan(f.height, 0) }
    }
}

@MainActor
final class WorkspaceModelTests: XCTestCase {
    private func defaults() -> UserDefaults {
        let name = "pfb.test.\(UUID().uuidString)"
        let d = UserDefaults(suiteName: name)!
        d.removePersistentDomain(forName: name)
        return d
    }

    func testPersistsAcrossInstances() {
        let d = defaults()
        let a = WorkspaceModel(defaults: d, key: "k")
        a.setLayout(2)
        a.open("401000001"); a.open("401000002")
        let b = WorkspaceModel(defaults: d, key: "k")
        XCTAssertEqual(b.state, a.state)
        XCTAssertEqual(b.state.open, ["401000001", "401000002"])
    }

    func testNilKeyIsNotSaved() {
        let d = defaults()
        let a = WorkspaceModel(defaults: d, key: nil)
        a.open("401000001")
        XCTAssertTrue(WorkspaceModel(defaults: d, key: WorkspaceModel.primaryKey).state.open.isEmpty)
    }

    func testRouterOpensGamesInTheGamesTab() {
        let router = Router(workspace: WorkspaceModel(defaults: defaults(), key: nil))
        router.open(.game("401000001"))
        XCTAssertEqual(router.tab, .games)
        XCTAssertEqual(router.gameID, "401000001")
        router.open(.tab(.board))
        XCTAssertNil(router.gameID)
        XCTAssertEqual(router.workspace.state.open, ["401000001"], "leaving the games view keeps the open set")
        XCTAssertTrue(router.open(url: URL(string: "pfb://game/401000002")!))
        XCTAssertEqual(router.workspace.state.open.count, 2)
        XCTAssertTrue(router.open(url: URL(string: "pfb://games")!))
        XCTAssertEqual(router.tab, .games)
    }

    private struct NeverAPI: BoardAPI {
        func live(season: Int?, week: Int?) async throws -> LivePayload { throw APIError.offline }
        func game(id: String) async throws -> GameSheet { throw APIError.offline }
        func snapshot() async throws -> Snapshot { throw APIError.offline }
        func metrics() async throws -> Metrics { throw APIError.offline }
    }

    func testOnlyVisibleGamesPollAndClosedStoresDrop() {
        let cache = GameStoreCache { GameStore(gameID: $0, api: NeverAPI()) }
        let a = cache.store(for: "a"), b = cache.store(for: "b")
        cache.sync(visible: ["a"], open: ["a", "b"])
        XCTAssertTrue(a.isPolling)
        XCTAssertFalse(b.isPolling)
        cache.sync(visible: ["b"], open: ["a", "b"])
        XCTAssertFalse(a.isPolling)
        XCTAssertTrue(b.isPolling)
        cache.sync(visible: [], open: ["a"])
        XCTAssertFalse(b.isPolling)
        XCTAssertFalse(cache.store(for: "b") === b, "a closed game's store is dropped")
        XCTAssertTrue(cache.store(for: "a") === a, "a hidden game keeps its store")
        cache.stopAll()
    }

    func testSceneCountingKeepsPollingWhileAnyWindowIsActive() {
        let board = BoardStore(api: NeverAPI())
        let s1 = UUID(), s2 = UUID()
        board.setActive(true, scene: s1); board.setActive(true, scene: s2)
        board.setActive(false, scene: s1)
        XCTAssertTrue(board.isActive)
        board.setActive(false, scene: s2)
        XCTAssertFalse(board.isActive)
    }
}

@MainActor
final class WorkspaceClaimTests: XCTestCase {
    func testOnlyFirstWindowSaves() {
        let d = UserDefaults(suiteName: "claim-\(UUID().uuidString)")!
        let a = WorkspaceModel(defaults: d, key: "k", deferClaim: true)
        let b = WorkspaceModel(defaults: d, key: "k", deferClaim: true)
        a.claimSaving()
        b.open("g9")
        b.claimSaving()
        XCTAssertTrue(b.state.open.isEmpty)
        a.open("g1")
        b.open("g2")
        XCTAssertEqual(WorkspaceModel(defaults: d, key: "k").state.open, ["g1"])
    }
}
