import XCTest

final class PlayerBoxTests: XCTestCase {
    func testFixtureDecodesAndOrdersByContract() throws {
        let sheet: GameSheet = try Fixture.load("game_playerbox")
        let box = sheet.playerBox
        XCTAssertTrue(box.ready)
        XCTAssertEqual(box.away.map(\.key), ["passing", "rushing", "specialTeams"], "known keys first in contract order, unknown after")
        XCTAssertEqual(box.home.map(\.key), ["receiving"])
        let passing = box.away[0]
        XCTAssertEqual(passing.labels, ["C/ATT", "YDS", "TD", "INT"])
        XCTAssertEqual(passing.long[0], "Completions/Attempts")
        XCTAssertEqual(passing.rows[0], PlayerBoxRow(id: "3139477", name: "Patrick Mahomes", number: "15", position: "QB", stats: ["22/31", "254", "2", "0"]))
        XCTAssertEqual(passing.totals, ["22/31", "254", "2", "0"])
        XCTAssertEqual(box.home[0].totals, [])
        XCTAssertEqual(passing.accessibilityLabel(for: passing.rows[0]), "Patrick Mahomes, C/ATT 22/31, YDS 254, TD 2, INT 0")
    }

    func testRealServerPayloadHasCategoriesForBothTeams() throws {
        let sheet: GameSheet = try Fixture.load("game_playerbox_real")
        let box = sheet.playerBox
        XCTAssertTrue(box.ready)
        XCTAssertEqual(box.away.first?.key, "passing")
        XCTAssertEqual(box.home.first?.key, "passing")
        for cat in box.away + box.home {
            XCTAssertFalse(cat.rows.isEmpty)
            XCTAssertEqual(cat.long.count, cat.labels.count)
            XCTAssertTrue(cat.rows.allSatisfy { $0.stats.count == cat.labels.count })
        }
    }

    func testMissingKeyIsNotReady() throws {
        let sheet: GameSheet = try Fixture.load("game_live")
        XCTAssertFalse(sheet.playerBox.ready)
        XCTAssertEqual(sheet.playerBox, PlayerBox())
    }

    func testExplicitNotReadyAndUnknownKeys() throws {
        let sheet: GameSheet = try Fixture.decode(#"{"id":"1","playerBox":{"ready":false,"away":[],"home":[],"extra":1},"newThing":[1]}"#)
        XCTAssertFalse(sheet.playerBox.ready)
    }

    func testBadTypesDoNotFailTheSheet() throws {
        for junk in ["\"x\"", "5", "[]", "null", "{\"away\":\"no\",\"home\":{}}"] {
            let sheet: GameSheet = try Fixture.decode("{\"id\":\"1\",\"playerBox\":\(junk)}")
            XCTAssertFalse(sheet.playerBox.ready, junk)
        }
    }

    func testStatsArePaddedTruncatedAndCoerced() throws {
        let sheet: GameSheet = try Fixture.decode("""
        {"id":"1","playerBox":{"away":[{"key":"rushing","labels":["CAR","YDS","TD"],"long":["Carries"],
          "rows":[{"name":"A","stats":["1"]},{"name":"B","stats":["1",22,3.5,"extra","more"]},{"no":"7","stats":["9"]},"junk",{"name":"C","stats":"bad"}],
          "totals":["5"]}],
         "home":[{"key":"passing","labels":["YDS"],"rows":[]},{"labels":["YDS"],"rows":[{"name":"Z","stats":["1"]}]}]}}
        """)
        let c = sheet.playerBox.away[0]
        XCTAssertEqual(c.title, "Rushing")
        XCTAssertEqual(c.long, ["Carries", "", ""])
        XCTAssertEqual(c.rows.map(\.name), ["A", "B", "C"], "rows without a name and non-objects are dropped")
        XCTAssertEqual(c.rows[0].stats, ["1", "", ""])
        XCTAssertEqual(c.rows[1].stats, ["1", "22", "3.5"])
        XCTAssertEqual(c.rows[2].stats, ["", "", ""])
        XCTAssertEqual(c.totals, ["5", "", ""])
        XCTAssertEqual(sheet.playerBox.home, [], "no rows or no key means no category")
        XCTAssertTrue(sheet.playerBox.ready)
    }

    func testLimitsAndTitleFallback() {
        let labels = (0..<20).map { "L\($0)" }
        let rows = (0..<70).map { PlayerBoxRow(name: "P\($0)", stats: []) }
        let c = PlayerBoxCategory(key: "kickReturns", labels: labels, rows: rows)
        XCTAssertEqual(c.labels.count, 14)
        XCTAssertEqual(c.rows.count, 60)
        XCTAssertEqual(c.rows[0].stats.count, 14)
        XCTAssertEqual(c.title, "Kick Returns")
    }

    func testTeamFiltering() throws {
        let box = try Fixture.load("game_playerbox", as: GameSheet.self).playerBox
        XCTAssertEqual(box.groups(.both).map(\.side), [.away, .home])
        XCTAssertEqual(box.groups(.away).map(\.side), [.away])
        XCTAssertEqual(box.groups(.home).first?.categories.map(\.key), ["receiving"])
        XCTAssertEqual(PlayerBox(away: box.away).groups(.home).count, 0)
    }
}
