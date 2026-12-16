import XCTest
@testable import Prisma

final class AddressBarTests: XCTestCase {
    private let engine = SearchEngine.duckDuckGo

    func testBareDomainBecomesHTTPS() {
        XCTAssertEqual(AddressBar.url(from: "example.com", engine: engine)?.absoluteString, "https://example.com")
        XCTAssertEqual(AddressBar.url(from: "news.example.co.uk/a", engine: engine)?.absoluteString,
                       "https://news.example.co.uk/a")
    }

    func testExplicitSchemeIsKept() {
        XCTAssertEqual(AddressBar.url(from: "http://example.com/x", engine: engine)?.absoluteString,
                       "http://example.com/x")
        XCTAssertEqual(AddressBar.url(from: "about:home", engine: engine)?.absoluteString, "about:home")
    }

    func testLocalhostGetsHTTP() {
        XCTAssertEqual(AddressBar.url(from: "localhost:8080", engine: engine)?.absoluteString,
                       "http://localhost:8080")
        XCTAssertEqual(AddressBar.url(from: "127.0.0.1:12000/app", engine: engine)?.absoluteString,
                       "http://127.0.0.1:12000/app")
    }

    func testSearchFallback() {
        let url = AddressBar.url(from: "swift ui kit", engine: engine)?.absoluteString ?? ""
        XCTAssertTrue(url.hasPrefix("https://duckduckgo.com/?q="))
        XCTAssertTrue(url.contains("swift%20ui%20kit"))
    }

    func testSearchEncodesReservedCharacters() {
        let url = AddressBar.url(from: "a&b=c+d#e", engine: engine)?.absoluteString ?? ""
        XCTAssertEqual(url, "https://duckduckgo.com/?q=a%26b%3Dc%2Bd%23e")
    }

    func testSingleWordIsSearch() {
        let url = AddressBar.url(from: "swift", engine: SearchEngine.google)?.absoluteString ?? ""
        XCTAssertTrue(url.hasPrefix("https://www.google.com/search?q=swift"))
    }

    func testEmptyInput() {
        XCTAssertNil(AddressBar.url(from: "   ", engine: engine))
    }

    func testDisplayTextHidesHomePage() {
        XCTAssertEqual(AddressBar.displayText(for: URL(string: "about:home")), "")
        XCTAssertEqual(AddressBar.displayText(for: URL(string: "https://example.com")), "https://example.com")
        XCTAssertEqual(AddressBar.displayText(for: nil), "")
    }
}
