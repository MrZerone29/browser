import XCTest
@testable import Prisma

final class AppConfigTests: XCTestCase {
    func testDefaultsPreferCloudflareAndBlocking() {
        let config = AppConfig()
        XCTAssertEqual(config.dns.mode, .custom)
        XCTAssertEqual(config.dns.activeServers.first, "https://cloudflare-dns.com/dns-query")
        XCTAssertTrue(config.dns.isAdBlockingEnabled)
        XCTAssertEqual(config.searchEngine.name, "DuckDuckGo")
    }

    func testAutomaticModeUsesNoCustomServers() {
        var config = AppConfig()
        config.dns.mode = .automatic
        XCTAssertTrue(config.dns.activeServers.isEmpty)
    }

    func testActiveServersDeduplicatesAndValidates() {
        var config = AppConfig()
        config.dns.primaryServer = "https://cloudflare-dns.com/dns-query"
        config.dns.secondaryServer = "https://cloudflare-dns.com/dns-query"
        XCTAssertEqual(config.dns.activeServers.count, 1)

        config.dns.secondaryServer = "ftp://bad"
        XCTAssertEqual(config.dns.activeServers.count, 1)

        config.dns.secondaryServer = "https://dns.google/dns-query"
        XCTAssertEqual(config.dns.activeServers, ["https://cloudflare-dns.com/dns-query", "https://dns.google/dns-query"])
    }

    func testInvalidServerURLs() {
        XCTAssertFalse(DNSConfig.isValidServerURL(""))
        XCTAssertFalse(DNSConfig.isValidServerURL("cloudflare-dns.com"))
        XCTAssertFalse(DNSConfig.isValidServerURL("ftp://cloudflare-dns.com/dns-query"))
        XCTAssertTrue(DNSConfig.isValidServerURL("https://cloudflare-dns.com/dns-query"))
    }

    func testBlockingFlag() {
        var config = AppConfig()
        config.dns.blockAds = false
        config.dns.blockTrackers = false
        config.dns.blockMalware = false
        XCTAssertFalse(config.dns.isAdBlockingEnabled)
        config.dns.blockTrackers = true
        XCTAssertTrue(config.dns.isAdBlockingEnabled)
    }

    func testRoundTripThroughStore() {
        let defaults = UserDefaults(suiteName: "com.prisma.tests.config")!
        defaults.removePersistentDomain(forName: "com.prisma.tests.config")
        let store = UserDefaultsConfigStore(defaults: defaults)

        var config = store.load()
        config.searchEngineName = "Brave"
        config.maxCachedTabs = 5
        config.dns.blockAds = false
        store.save(config)

        let reloaded = UserDefaultsConfigStore(defaults: defaults).load()
        XCTAssertEqual(reloaded, config)
    }

    func testStoreFallsBackToDefaultsOnCorruptData() {
        let defaults = UserDefaults(suiteName: "com.prisma.tests.corrupt")!
        defaults.removePersistentDomain(forName: "com.prisma.tests.corrupt")
        defaults.set(Data("not json".utf8), forKey: "app.config.v1")
        XCTAssertEqual(UserDefaultsConfigStore(defaults: defaults).load(), AppConfig())
    }

    func testZoomIsClamped() {
        var config = AppConfig()
        XCTAssertEqual(config.pageZoom, 1.0)
        config.zoomBy(1.5)
        XCTAssertEqual(config.pageZoom, 1.5, accuracy: 0.0001)
        config.zoomBy(100)
        XCTAssertEqual(config.pageZoom, AppConfig.pageZoomRange.upperBound, accuracy: 0.0001)
        config.zoomBy(0.0001)
        XCTAssertEqual(config.pageZoom, AppConfig.pageZoomRange.lowerBound, accuracy: 0.0001)
    }

    func testNewSettingsRoundTrip() {
        let defaults = UserDefaults(suiteName: "com.prisma.tests.zoom")!
        defaults.removePersistentDomain(forName: "com.prisma.tests.zoom")
        let store = UserDefaultsConfigStore(defaults: defaults)
        var config = store.load()
        config.pageZoom = 1.75
        config.toolbarAtTop = true
        config.hideChromeWhileScrolling = false
        store.save(config)
        let reloaded = UserDefaultsConfigStore(defaults: defaults).load()
        XCTAssertEqual(reloaded.pageZoom, 1.75)
        XCTAssertTrue(reloaded.toolbarAtTop)
        XCTAssertFalse(reloaded.hideChromeWhileScrolling)
    }

    func testSearchEngineLookup() {
        XCTAssertEqual(SearchEngine.named("Google").name, "Google")
        XCTAssertEqual(SearchEngine.named("Nope").name, "DuckDuckGo")
        XCTAssertEqual(SearchEngine.named(nil).name, "DuckDuckGo")
    }
}
