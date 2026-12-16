import XCTest
@testable import Prisma

final class TabHistoryTests: XCTestCase {
    private let a = URL(string: "https://a.example")!
    private let b = URL(string: "https://b.example")!
    private let c = URL(string: "https://c.example")!
    private let d = URL(string: "https://d.example")!

    func testVisitsAppendAndTrackCurrent() {
        let history = TabHistory(limit: 10)
        history.visit(a)
        history.visit(b)
        XCTAssertEqual(history.current?.url, b)
        XCTAssertTrue(history.canGoBack)
        XCTAssertFalse(history.canGoForward)
    }

    func testBackAndForward() {
        let history = TabHistory(limit: 10)
        history.visit(a)
        history.visit(b)
        history.visit(c)
        XCTAssertEqual(history.back()?.url, b)
        XCTAssertEqual(history.back()?.url, a)
        XCTAssertNil(history.back())
        XCTAssertEqual(history.forward()?.url, b)
        XCTAssertEqual(history.forward()?.url, c)
        XCTAssertNil(history.forward())
    }

    func testVisitingAfterBackTruncatesForwardEntries() {
        let history = TabHistory(limit: 10)
        history.visit(a)
        history.visit(b)
        history.visit(c)
        _ = history.back()
        _ = history.back()
        history.visit(d)
        XCTAssertEqual(history.entries.map { $0.url }, [a, d])
        XCTAssertFalse(history.canGoForward)
    }

    func testDuplicateVisitOnlyUpdatesTitle() {
        let history = TabHistory(limit: 10)
        history.visit(a, title: "First")
        history.visit(a, title: "Second")
        XCTAssertEqual(history.entries.count, 1)
        XCTAssertEqual(history.current?.title, "Second")
    }

    func testLimitDropsOldestEntries() {
        let history = TabHistory(limit: 3)
        [a, b, c, d].forEach { history.visit($0) }
        XCTAssertEqual(history.entries.map { $0.url }, [b, c, d])
        XCTAssertEqual(history.current?.url, d)
        XCTAssertEqual(history.back()?.url, c)
    }

    func testTitleUpdateOnlyForCurrent() {
        let history = TabHistory(limit: 10)
        history.visit(a, title: "A")
        history.visit(b, title: "B")
        history.updateTitle("B2")
        XCTAssertEqual(history.current?.title, "B2")
        XCTAssertEqual(history.entries.first?.title, "A")
    }

    func testClear() {
        let history = TabHistory(limit: 10)
        history.visit(a)
        history.clear()
        XCTAssertNil(history.current)
        XCTAssertFalse(history.canGoBack)
    }
}

final class TabManagerTests: XCTestCase {
    private final class MemoryStore: TabSnapshotStoring {
        var snapshots: [TabSnapshot] = []
        func load() -> [TabSnapshot] { snapshots }
        func save(_ snapshots: [TabSnapshot]) { self.snapshots = snapshots }
    }

    private func config(cached: Int = 3, history: Int = 100) -> AppConfig {
        var config = AppConfig()
        config.maxCachedTabs = cached
        config.maxTabHistory = history
        return config
    }

    func testNewTabBecomesSelected() {
        let manager = TabManager(snapshotStore: MemoryStore(), config: config())
        let first = manager.newTab()
        let second = manager.newTab()
        XCTAssertEqual(manager.tabs.count, 2)
        XCTAssertEqual(manager.selectedID, second.id)
        XCTAssertNotEqual(first.id, second.id)
    }

    func testClosingSelectedTabSelectsNeighbour() {
        let manager = TabManager(snapshotStore: MemoryStore(), config: config())
        let first = manager.newTab()
        let second = manager.newTab()
        let third = manager.newTab()
        manager.select(second.id)
        manager.close(second.id)
        XCTAssertEqual(manager.tabs.count, 2)
        XCTAssertEqual(manager.selectedID, third.id)
        manager.close(third.id)
        XCTAssertEqual(manager.selectedID, first.id)
        manager.close(first.id)
        XCTAssertNil(manager.selectedID)
    }

    func testUpdatePersistsSnapshot() {
        let store = MemoryStore()
        let manager = TabManager(snapshotStore: store, config: config())
        let tab = manager.newTab()
        manager.update(id: tab.id, url: URL(string: "https://example.com")!, title: "Example")
        XCTAssertEqual(store.snapshots.first?.url, "https://example.com")
        XCTAssertEqual(store.snapshots.first?.title, "Example")
    }

    func testRestoreRebuildsTabsWithoutHistoryStack() {
        let store = MemoryStore()
        store.snapshots = [TabSnapshot(url: "https://one.example", title: "One"),
                           TabSnapshot(url: "https://two.example", title: "Two")]
        let manager = TabManager(snapshotStore: store, config: config())
        manager.restore()
        XCTAssertEqual(manager.tabs.count, 2)
        XCTAssertEqual(manager.tabs[1].url?.absoluteString, "https://two.example")
        XCTAssertFalse(manager.tabs[0].history.canGoBack)
        XCTAssertEqual(manager.tabs[0].history.entries.count, 1)
    }

    func testEvictionKeepsSelectedTabAndMostRecent() {
        let manager = TabManager(snapshotStore: MemoryStore(), config: config(cached: 2))
        var evicted: [UUID] = []
        manager.onEvict = { evicted.append($0) }
        let first = manager.newTab()
        let second = manager.newTab()
        let third = manager.newTab()
        manager.select(first.id)
        manager.evictIfNeeded()
        XCTAssertFalse(evicted.contains(first.id), "selected tab must survive")
        XCTAssertFalse(evicted.contains(third.id), "most recent tab must survive")
        XCTAssertEqual(evicted, [second.id])
    }

    func testClosingTabEvictsItsWebView() {
        let manager = TabManager(snapshotStore: MemoryStore(), config: config())
        var evicted: [UUID] = []
        manager.onEvict = { evicted.append($0) }
        let a = manager.newTab()
        let b = manager.newTab()
        manager.close(a.id)
        XCTAssertEqual(evicted, [a.id])
        XCTAssertFalse(evicted.contains(b.id))
    }

    func testSelectingTabMakesItTheMostRecent() {
        let manager = TabManager(snapshotStore: MemoryStore(), config: config(cached: 2))
        var evicted: [UUID] = []
        let a = manager.newTab()
        _ = manager.newTab()
        _ = manager.newTab()
        manager.select(a.id)
        manager.onEvict = { evicted.append($0) }
        manager.evictIfNeeded()
        XCTAssertFalse(evicted.contains(a.id), "newly selected tab must not be evicted")
    }

    func testCloseAllEvictsEveryWebView() {
        let manager = TabManager(snapshotStore: MemoryStore(), config: config())
        var evicted: [UUID] = []
        manager.onEvict = { evicted.append($0) }
        let a = manager.newTab()
        let b = manager.newTab()
        manager.closeAll()
        XCTAssertTrue(manager.tabs.isEmpty)
        XCTAssertEqual(Set(evicted), Set([a.id, b.id]))
    }
}
