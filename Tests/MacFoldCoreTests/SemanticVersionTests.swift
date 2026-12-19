import XCTest
@testable import MacFoldCore

final class SemanticVersionTests: XCTestCase {
    func testParsesValidVersions() {
        XCTAssertEqual(SemanticVersion(string: "1.2.3"), SemanticVersion(major: 1, minor: 2, patch: 3))
        XCTAssertEqual(SemanticVersion(string: "v1.2.3"), SemanticVersion(major: 1, minor: 2, patch: 3))
        XCTAssertEqual(SemanticVersion(string: "V2.0"), SemanticVersion(major: 2, minor: 0, patch: 0))
        XCTAssertEqual(SemanticVersion(string: "v1.4.2-beta.1"), SemanticVersion(major: 1, minor: 4, patch: 2))
        XCTAssertEqual(SemanticVersion(string: " 1.0.5+build42 "), SemanticVersion(major: 1, minor: 0, patch: 5))
    }

    func testRejectsInvalidVersions() {
        XCTAssertNil(SemanticVersion(string: ""))
        XCTAssertNil(SemanticVersion(string: "1"))
        XCTAssertNil(SemanticVersion(string: "1.2.3.4"))
        XCTAssertNil(SemanticVersion(string: "abc"))
        XCTAssertNil(SemanticVersion(string: "v1.x.0"))
        XCTAssertNil(SemanticVersion(string: "1..2"))
    }

    func testComparesMajorMinorPatch() {
        XCTAssertLessThan(SemanticVersion(major: 1, minor: 0, patch: 0), SemanticVersion(major: 1, minor: 0, patch: 1))
        XCTAssertLessThan(SemanticVersion(major: 1, minor: 0, patch: 9), SemanticVersion(major: 1, minor: 1, patch: 0))
        XCTAssertLessThan(SemanticVersion(major: 1, minor: 9, patch: 9), SemanticVersion(major: 2, minor: 0, patch: 0))
        XCTAssertEqual(SemanticVersion(string: "v1.0")!, SemanticVersion(string: "1.0.0")!)
    }
}
