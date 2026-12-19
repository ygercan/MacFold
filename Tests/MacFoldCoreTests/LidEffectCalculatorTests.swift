import XCTest
@testable import MacFoldCore

final class LidEffectCalculatorTests: XCTestCase {
    func testDisabledReturnsClear() {
        var settings = MacFoldSettings.default
        settings.isEnabled = false

        let output = LidEffectCalculator.evaluate(angle: 15.0, settings: settings)
        XCTAssertEqual(output, .clear)
    }

    func testAboveStartAngleIsClear() {
        let output = LidEffectCalculator.evaluate(angle: 100.0, settings: .default)
        XCTAssertEqual(output.continuousBlurRadius, 0.0, accuracy: 0.0001)
        XCTAssertEqual(output.dimIntensity, 0.0, accuracy: 0.0001)
        XCTAssertFalse(output.isOverlayVisible)
        XCTAssertFalse(output.shouldHideCursor)
    }

    func testSmoothstepEntryRangeBetweenZeroAndSixPx() {
        var settings = MacFoldSettings.default
        settings.easingPower = 1.0
        settings.blurStartAngle = 90.0
        settings.blurEndAngle = 30.0
        settings.maxBlurRadius = 60.0

        // At 87°, blurNorm = 0.05 -> radius = 3.0px (half of 6.0px entryThreshold)
        let output = LidEffectCalculator.evaluate(angle: 87.0, settings: settings)
        XCTAssertTrue(output.isOverlayVisible)
        XCTAssertEqual(output.continuousBlurRadius, 3.0, accuracy: 0.0001)
        XCTAssertEqual(output.overlayBlurRadius, 6)
        XCTAssertEqual(output.overlayWindowAlpha, 0.5, accuracy: 0.0001)
        XCTAssertFalse(output.shouldHideCursor)
    }

    func testFullBlurAndDimAtClosedAngle() {
        let output = LidEffectCalculator.evaluate(angle: 10.0, settings: .default)
        XCTAssertTrue(output.isOverlayVisible)
        XCTAssertEqual(output.continuousBlurRadius, 64.0, accuracy: 0.0001)
        XCTAssertEqual(output.dimIntensity, 1.0, accuracy: 0.0001)
        XCTAssertEqual(output.dimPercent, 100)
        XCTAssertTrue(output.shouldHideCursor)
        XCTAssertEqual(output.overlayBlurRadius, 64)
        XCTAssertEqual(output.overlayWindowAlpha, 1.0, accuracy: 0.0001)
        XCTAssertEqual(output.overlayBackgroundAlpha, 1.0, accuracy: 0.0001)
    }

    func testStageTwoDimDisabledLeavesDimZero() {
        var settings = MacFoldSettings.default
        settings.fadeOutEnabled = false

        let output = LidEffectCalculator.evaluate(angle: 15.0, settings: settings)
        XCTAssertEqual(output.continuousBlurRadius, 64.0, accuracy: 0.0001)
        XCTAssertEqual(output.dimIntensity, 0.0, accuracy: 0.0001)
        XCTAssertEqual(output.overlayBackgroundAlpha, LidEffectCalculator.minOverlayBackgroundAlpha, accuracy: 0.0001)
    }

    func testCursorHidesAtTwentyPercentBlur() {
        var settings = MacFoldSettings.default
        settings.easingPower = 1.0
        settings.fadeOutEnabled = false
        settings.blurStartAngle = 90.0
        settings.blurEndAngle = 40.0

        let belowThreshold = LidEffectCalculator.evaluate(angle: 81.0, settings: settings)
        XCTAssertFalse(belowThreshold.shouldHideCursor)

        let atThreshold = LidEffectCalculator.evaluate(angle: 80.0, settings: settings)
        XCTAssertTrue(atThreshold.shouldHideCursor)
    }
}
