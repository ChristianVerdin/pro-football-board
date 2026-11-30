import SwiftUI
import XCTest

final class TextZoomTests: XCTestCase {
    func testStartsFollowingTheSystem() {
        XCTAssertNil(TextZoomSteps().size)
    }

    func testZoomInStartsFromTheSystemSize() {
        var z = TextZoomSteps()
        z.zoomIn(system: .large)
        XCTAssertEqual(z.size, .xLarge)
        z.zoomIn(system: .large)
        XCTAssertEqual(z.size, .xxLarge)
    }

    func testZoomOutStartsFromTheSystemSize() {
        var z = TextZoomSteps()
        z.zoomOut(system: .xxxLarge)
        XCTAssertEqual(z.size, .xxLarge)
    }

    func testClampsAtBothEnds() {
        var z = TextZoomSteps(index: TextZoomSteps.scale.count - 1)
        XCTAssertFalse(z.canZoomIn(system: .large))
        z.zoomIn(system: .large)
        XCTAssertEqual(z.size, .accessibility3)
        z = TextZoomSteps(index: 0)
        XCTAssertFalse(z.canZoomOut(system: .large))
        z.zoomOut(system: .large)
        XCTAssertEqual(z.size, .xSmall)
    }

    func testSystemBeyondTheScaleCountsAsTheTopStep() {
        var z = TextZoomSteps()
        XCTAssertFalse(z.canZoomIn(system: .accessibility5))
        z.zoomOut(system: .accessibility5)
        XCTAssertEqual(z.size, .accessibility2)
    }

    func testResetReturnsToTheSystem() {
        var z = TextZoomSteps(index: 5)
        z.reset()
        XCTAssertNil(z.size)
    }

    func testOutOfRangeIndexIsClamped() {
        XCTAssertEqual(TextZoomSteps(index: 99).size, .accessibility3)
        XCTAssertEqual(TextZoomSteps(index: -3).size, .xSmall)
    }

    @MainActor func testPersistsAcrossLaunches() {
        let d = UserDefaults(suiteName: "pfb.zoom.test")!
        d.removePersistentDomain(forName: "pfb.zoom.test")
        let a = TextZoom(defaults: d)
        a.system = .large
        a.zoomIn()
        XCTAssertEqual(TextZoom(defaults: d).size, .xLarge)
        a.reset()
        XCTAssertNil(TextZoom(defaults: d).size)
    }
}
