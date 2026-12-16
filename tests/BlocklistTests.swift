import XCTest
@testable import Prisma

final class BlocklistTests: XCTestCase {
    func testParsesHostsFileLines() {
        let text = """
        # comment
        0.0.0.0 ads.example.com
        127.0.0.1 tracker.example.net
        """
        let parsed = BlocklistParser.parse(text)
        XCTAssertEqual(parsed, ["ads.example.com", "tracker.example.net"])
    }

    func testParsesAdblockSyntax() {
        let text = """
        ||banner.example.org^
        ||cdn.example.org^$third-party
        example.net
        ! ignored
        """
        let parsed = BlocklistParser.parse(text)
        XCTAssertTrue(parsed.contains("banner.example.org"))
        XCTAssertTrue(parsed.contains("cdn.example.org"))
        XCTAssertTrue(parsed.contains("example.net"))
        XCTAssertFalse(parsed.contains("ignored"))
    }

    func testRejectsInvalidEntries() {
        XCTAssertNil(BlocklistParser.host(from: "localhost"))
        XCTAssertNil(BlocklistParser.host(from: "0.0.0.0"))
        XCTAssertNil(BlocklistParser.host(from: "::1"))
        XCTAssertNil(BlocklistParser.host(from: "http://example.com/path"))
        XCTAssertNil(BlocklistParser.host(from: ""))
    }

    func testSubdomainMatching() {
        let matcher = DomainMatcher(["doubleclick.net"])
        XCTAssertTrue(matcher.matches("doubleclick.net"))
        XCTAssertTrue(matcher.matches("ad.doubleclick.net"))
        XCTAssertTrue(matcher.matches("AD.DoubleClick.NET."))
        XCTAssertFalse(matcher.matches("notdoubleclick.net"))
        XCTAssertFalse(matcher.matches("example.com"))
    }

    func testURLMatching() {
        let matcher = DomainMatcher(["ads.example.com"])
        XCTAssertTrue(matcher.matches(url: URL(string: "https://ads.example.com/banner.png")!))
        XCTAssertFalse(matcher.matches(url: URL(string: "https://example.com")!))
    }

    func testEmptyMatcherMatchesNothing() {
        let matcher = DomainMatcher()
        XCTAssertTrue(matcher.isEmpty)
        XCTAssertFalse(matcher.matches("example.com"))
    }

    func testBundledListIsClean() {
        for domain in BundledBlocklist.domains {
            XCTAssertEqual(BlocklistParser.normalize(domain), domain, "invalid entry \(domain)")
        }
    }
}
