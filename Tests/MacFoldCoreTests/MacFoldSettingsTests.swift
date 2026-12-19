import XCTest
@testable import MacFoldCore

final class MacFoldSettingsTests: XCTestCase {
    private var suiteName: String!
    private var userDefaults: UserDefaults!

    override func setUp() {
        super.setUp()
        suiteName = "com.ygercan.macfold.tests.\(UUID().uuidString)"
        userDefaults = UserDefaults(suiteName: suiteName)
    }

    override func tearDown() {
        if let suiteName {
            userDefaults?.removePersistentDomain(forName: suiteName)
        }
        userDefaults = nil
        suiteName = nil
        super.tearDown()
    }

    func testDefaultsMatchV1AndDisableAutomaticUpdates() {
        let defaults = MacFoldSettings.default
        XCTAssertTrue(defaults.isEnabled)
        XCTAssertEqual(defaults.blurStartAngle, 90.0)
        XCTAssertEqual(defaults.blurEndAngle, 35.0)
        XCTAssertEqual(defaults.maxBlurRadius, 64.0)
        XCTAssertTrue(defaults.fadeOutEnabled)
        XCTAssertTrue(defaults.hardwareDimEnabled)
        XCTAssertEqual(defaults.dimStartAngle, 40.0)
        XCTAssertEqual(defaults.dimEndAngle, 20.0)
        XCTAssertEqual(defaults.maxDarkness, 1.0)
        XCTAssertEqual(defaults.easingPower, 1.4)
        XCTAssertTrue(defaults.showAngleInMenuBar)
        XCTAssertFalse(defaults.autoCheckUpdatesWeekly)
    }

    func testStoreUsesLegacyUserDefaultsKeysAndReset() {
        // Simulate existing v1.0.0 user preferences stored under legacy keys.
        userDefaults.set(false, forKey: "isEnabled")
        userDefaults.set(105.0, forKey: "blurStartAngle")
        userDefaults.set(45.0, forKey: "blurEndAngle")
        userDefaults.set(80.0, forKey: "maxBlurRadius")
        userDefaults.set(false, forKey: "showAngleInMenuBar")

        let store = MacFoldSettingsStore(userDefaults: userDefaults)
        let loaded = store.load()
        XCTAssertFalse(loaded.isEnabled)
        XCTAssertEqual(loaded.blurStartAngle, 105.0)
        XCTAssertEqual(loaded.blurEndAngle, 45.0)
        XCTAssertEqual(loaded.maxBlurRadius, 80.0)
        XCTAssertFalse(loaded.showAngleInMenuBar)
        XCTAssertFalse(loaded.autoCheckUpdatesWeekly)

        var updated = loaded
        updated.autoCheckUpdatesWeekly = true
        updated.easingPower = 2.0
        store.save(updated)
        XCTAssertEqual(store.load(), updated)

        let resetSettings = store.reset()
        XCTAssertEqual(resetSettings, .default)
        XCTAssertEqual(store.load(), .default)
    }

    func testSanitizeClampsBoundsAndEnforcesMinimumAngleGap() {
        let broken = MacFoldSettings(
            blurStartAngle: 50.0,
            blurEndAngle: 85.0,
            maxBlurRadius: 500.0,
            dimStartAngle: 20.0,
            dimEndAngle: 60.0,
            maxDarkness: 0.05,
            easingPower: 9.0
        )

        let sanitized = broken.sanitized()
        XCTAssertEqual(sanitized.blurStartAngle, 50.0)
        XCTAssertEqual(sanitized.blurEndAngle, 45.0)
        XCTAssertEqual(sanitized.maxBlurRadius, 100.0)
        XCTAssertEqual(sanitized.dimStartAngle, 20.0)
        XCTAssertEqual(sanitized.dimEndAngle, 15.0)
        XCTAssertEqual(sanitized.maxDarkness, 0.3)
        XCTAssertEqual(sanitized.easingPower, 2.5)
    }
}
