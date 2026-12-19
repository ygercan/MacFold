import XCTest
@testable import MacFoldCore

final class WakeGuardTests: XCTestCase {
    func testNoAnchorDoesNotSuppress() {
        var guardState = WakeGuard()
        XCTAssertFalse(guardState.shouldSuppressEffects(for: 60.0, blurStartAngle: 90.0))
    }

    func testEngagingAboveThresholdDoesNotSetAnchor() {
        var guardState = WakeGuard()
        guardState.engage(angle: 105.0, blurStartAngle: 90.0)
        XCTAssertNil(guardState.anchorAngle)
        XCTAssertFalse(guardState.shouldSuppressEffects(for: 80.0, blurStartAngle: 90.0))
    }

    func testDeadzoneSuppressesUntilThreeDegreesMovement() {
        var guardState = WakeGuard()
        guardState.engage(angle: 50.0, blurStartAngle: 90.0)

        XCTAssertTrue(guardState.shouldSuppressEffects(for: 52.5, blurStartAngle: 90.0))
        XCTAssertNotNil(guardState.anchorAngle)

        XCTAssertFalse(guardState.shouldSuppressEffects(for: 47.0, blurStartAngle: 90.0))
        XCTAssertNil(guardState.anchorAngle)
    }

    func testOpeningPastBlurStartReleasesAnchor() {
        var guardState = WakeGuard()
        guardState.engage(angle: 88.5, blurStartAngle: 90.0)

        XCTAssertTrue(guardState.shouldSuppressEffects(for: 89.5, blurStartAngle: 90.0))
        XCTAssertFalse(guardState.shouldSuppressEffects(for: 90.0, blurStartAngle: 90.0))
        XCTAssertNil(guardState.anchorAngle)
    }
}
