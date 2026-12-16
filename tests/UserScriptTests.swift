import XCTest
@testable import Prisma

final class UserScriptTests: XCTestCase {
    private let source = """
    // ==UserScript==
    // @name        Test Script
    // @match       https://example.com/*
    // @match       *://*.github.com/*
    // @exclude     https://example.com/private/*
    // @run-at      document-start
    // ==/UserScript==

    console.log("hello");
    """

    func testMetadataParsing() {
        let meta = UserScriptParser.metadata(in: source)
        XCTAssertEqual(meta["name"]?.stringValue, "Test Script")
        XCTAssertEqual(meta["match"]?.stringList, ["https://example.com/*", "*://*.github.com/*"])
        XCTAssertEqual(meta["exclude"]?.stringList, ["https://example.com/private/*"])
        XCTAssertEqual(meta["run-at"]?.stringValue, "document-start")
        XCTAssertNil(meta["not-in-header"])
    }

    func testMetadataStopsAtCode() {
        let meta = UserScriptParser.metadata(in: "console.log('x');\n// @name Late")
        XCTAssertNil(meta["name"])
    }

    func testScriptAppliesToMatchingURLs() {
        let script = UserScriptParser.script(named: "fallback", source: source)
        XCTAssertEqual(script.name, "Test Script")
        XCTAssertTrue(script.runAtDocumentStart)
        XCTAssertTrue(script.applies(to: URL(string: "https://example.com/page")!))
        XCTAssertTrue(script.applies(to: URL(string: "https://api.github.com/repos")!))
        XCTAssertFalse(script.applies(to: URL(string: "https://example.com/private/secret")!))
        XCTAssertFalse(script.applies(to: URL(string: "https://other.org")!))
    }

    func testWildcardOnlyMatchesEverything() {
        let script = UserScript(name: "all", source: "", matchPatterns: ["*"])
        XCTAssertTrue(script.applies(to: URL(string: "https://anything.dev/x")!))
    }

    func testEmptyMatchListMeansAllSites() {
        let script = UserScript(name: "all", source: "")
        XCTAssertTrue(script.applies(to: URL(string: "https://anything.dev/x")!))
    }

    func testGlobMatching() {
        XCTAssertTrue(UserScript.glob(match: "*.example.com", in: "ads.example.com"))
        XCTAssertFalse(UserScript.glob(match: "*.example.com", in: "example.com"))
        XCTAssertTrue(UserScript.glob(match: "example.com", in: "example.com"))
        XCTAssertTrue(UserScript.glob(match: "*", in: "anything"))
    }

    func testComposeIncludesOnlyEnabledScripts() {
        var enabled = UserScript(name: "on", source: "window.a = 1;", enabled: true)
        enabled.runAtDocumentStart = false
        var disabled = UserScript(name: "off", source: "window.b = 2;", enabled: false)
        disabled.runAtDocumentStart = false
        var early = UserScript(name: "early", source: "window.c = 3;", enabled: true)
        early.runAtDocumentStart = true

        let end = UserScriptParser.compose([enabled, disabled, early], documentStart: false)
        XCTAssertTrue(end.contains("window.a = 1;"))
        XCTAssertFalse(end.contains("window.b = 2;"))
        XCTAssertFalse(end.contains("window.c = 3;"))

        let start = UserScriptParser.compose([enabled, early], documentStart: true, gmStoreJSON: "{\"k\":1}")
        XCTAssertTrue(start.contains("window.c = 3;"))
        XCTAssertTrue(start.contains("window.__prismaGMStore = {\"k\":1}"))
    }

    func testComposeEscapesCommentTerminator() {
        let script = UserScript(name: "bad */ name", source: "1;")
        let output = UserScriptParser.compose([script], documentStart: false)
        XCTAssertFalse(output.contains("/* bad */ name"))
        XCTAssertTrue(output.contains("bad * / name"))
    }

    func testEmptyWhenNothingMatches() {
        XCTAssertEqual(UserScriptParser.compose([], documentStart: true), "")
    }
}
