import XCTest
@testable import MacFoldCore

final class LidAngleFilterTests: XCTestCase {
    func testInitialSeedReturnsRawAngle() {
        var filter = LidAngleFilter()
        XCTAssertEqual(filter.update(rawAngle: 95.0), 95.0)
        XCTAssertFalse(filter.isSettling(towards: 95.0))
    }

    func testSlowMovementUsesSmallAlpha() {
        var filter = LidAngleFilter(initialAngle: 80.0)
        let next = filter.update(rawAngle: 78.0)
        XCTAssertEqual(next, 80.0 * 0.86 + 78.0 * 0.14, accuracy: 0.0001)
        XCTAssertTrue(filter.isSettling(towards: 78.0))
    }

    func testFastMovementUsesLargerAlpha() {
        var filter = LidAngleFilter(initialAngle: 80.0)
        let next = filter.update(rawAngle: 70.0)
        XCTAssertEqual(next, 80.0 * 0.65 + 70.0 * 0.35, accuracy: 0.0001)
    }

    func testResetClearsOrReplacesSmoothedAngle() {
        var filter = LidAngleFilter(initialAngle: 60.0)
        filter.reset()
        XCTAssertNil(filter.smoothedAngle)
        XCTAssertFalse(filter.isSettling(towards: 60.0))

        filter.reset(to: 42.0)
        XCTAssertEqual(filter.smoothedAngle, 42.0)
    }
}
