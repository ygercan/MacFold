import XCTest
@testable import MacFoldCore

final class GitHubReleaseURLParserTests: XCTestCase {
    func testExtractsStandardTagURL() throws {
        let url = try XCTUnwrap(URL(string: "https://github.com/ygercan/MacCleanLock/releases/tag/v1.0.1"))
        let tag = GitHubReleaseURLParser.extractTag(from: url)
        XCTAssertEqual(tag, "v1.0.1")
        XCTAssertEqual(tag.flatMap(SemanticVersion.init(string:)), SemanticVersion(major: 1, minor: 0, patch: 1))
        XCTAssertFalse(GitHubReleaseURLParser.isReleasesIndexURL(url))
    }

    func testExtractsTagWithTrailingSlashAndQueryString() throws {
        let url = try XCTUnwrap(URL(string: "https://github.com/ygercan/MacCleanLock/releases/tag/v2.3.4/?foo=bar"))
        let tag = GitHubReleaseURLParser.extractTag(from: url)
        XCTAssertEqual(tag, "v2.3.4")
        XCTAssertEqual(tag.flatMap(SemanticVersion.init(string:)), SemanticVersion(major: 2, minor: 3, patch: 4))
    }

    func testDetectsReleasesIndexURLWhenNoReleaseExists() throws {
        let url = try XCTUnwrap(URL(string: "https://github.com/ygercan/MacCleanLock/releases"))
        XCTAssertNil(GitHubReleaseURLParser.extractTag(from: url))
        XCTAssertTrue(GitHubReleaseURLParser.isReleasesIndexURL(url))
    }

    func testRejectsUnrelatedURL() throws {
        let url = try XCTUnwrap(URL(string: "https://github.com/ygercan/MacCleanLock"))
        XCTAssertNil(GitHubReleaseURLParser.extractTag(from: url))
        XCTAssertFalse(GitHubReleaseURLParser.isReleasesIndexURL(url))
    }
}
