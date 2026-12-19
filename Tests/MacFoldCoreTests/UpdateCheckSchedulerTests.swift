import XCTest
@testable import MacFoldCore

final class UpdateCheckSchedulerTests: XCTestCase {
    private let referenceNow = Date(timeIntervalSince1970: 1_800_000_000)

    func testDisabledNeverRuns() {
        XCTAssertFalse(UpdateCheckScheduler.shouldRunAutomaticCheck(
            isEnabled: false,
            lastCheckedAt: nil,
            now: referenceNow
        ))
        XCTAssertFalse(UpdateCheckScheduler.shouldRunAutomaticCheck(
            isEnabled: false,
            lastCheckedAt: referenceNow.addingTimeInterval(-30 * 24 * 60 * 60),
            now: referenceNow
        ))
    }

    func testEnabledWithNilLastCheckRunsImmediately() {
        XCTAssertTrue(UpdateCheckScheduler.shouldRunAutomaticCheck(
            isEnabled: true,
            lastCheckedAt: nil,
            now: referenceNow
        ))
    }

    func testSixDaysElapsedDoesNotRun() {
        let sixDaysAgo = referenceNow.addingTimeInterval(-6 * 24 * 60 * 60)
        XCTAssertFalse(UpdateCheckScheduler.shouldRunAutomaticCheck(
            isEnabled: true,
            lastCheckedAt: sixDaysAgo,
            now: referenceNow
        ))
    }

    func testExactlySevenDaysElapsedRuns() {
        let sevenDaysAgo = referenceNow.addingTimeInterval(-UpdateCheckScheduler.weeklyInterval)
        XCTAssertTrue(UpdateCheckScheduler.shouldRunAutomaticCheck(
            isEnabled: true,
            lastCheckedAt: sevenDaysAgo,
            now: referenceNow
        ))
    }

    func testEightDaysElapsedRuns() {
        let eightDaysAgo = referenceNow.addingTimeInterval(-8 * 24 * 60 * 60)
        XCTAssertTrue(UpdateCheckScheduler.shouldRunAutomaticCheck(
            isEnabled: true,
            lastCheckedAt: eightDaysAgo,
            now: referenceNow
        ))
    }

    func testFutureTimestampDoesNotRun() {
        let tomorrow = referenceNow.addingTimeInterval(24 * 60 * 60)
        XCTAssertFalse(UpdateCheckScheduler.shouldRunAutomaticCheck(
            isEnabled: true,
            lastCheckedAt: tomorrow,
            now: referenceNow
        ))
    }
}
