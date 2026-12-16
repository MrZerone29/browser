import Foundation

/// Tracks open tabs and evicts the least recently used web views once the
/// configured cache limit is exceeded, keeping memory flat on older devices.
final class TabManager {
    private(set) var tabs: [BrowserTab] = []
    private(set) var selectedID: UUID?
    private let snapshotStore: TabSnapshotStoring
    private var maxCachedTabs: Int
    private var maxTabHistory: Int

    /// Called when a web view should be created or torn down.
    var onEvict: ((UUID) -> Void)?
    var onChange: (() -> Void)?

    init(snapshotStore: TabSnapshotStoring, config: AppConfig) {
        self.snapshotStore = snapshotStore
        self.maxCachedTabs = config.maxCachedTabs
        self.maxTabHistory = config.maxTabHistory
    }

    var selectedTab: BrowserTab? {
        tabs.first { $0.id == selectedID }
    }

    @discardableResult
    func newTab(url: URL? = nil, restoring snapshot: TabSnapshot? = nil) -> BrowserTab {
        let tab = BrowserTab(id: snapshot?.id ?? UUID(), historyLimit: maxTabHistory)
        tab.url = snapshot?.url.flatMap(URL.init(string:)) ?? url
        tab.title = snapshot?.title ?? ""
        if let url = tab.url {
            tab.history.visit(url, title: tab.title)
        }
        tabs.append(tab)
        selectedID = tab.id
        persist()
        onChange?()
        return tab
    }

    func select(_ id: UUID) {
        guard let tab = tabs.first(where: { $0.id == id }) else { return }
        let now = Date()
        // Never older than an untouched tab, otherwise tabs created in the
        // same run loop tick can evict the one the user just opened.
        tab.lastAccess = max(now, (tabs.map { $0.lastAccess }.max() ?? now).addingTimeInterval(0.001))
        selectedID = id
        onChange?()
    }

    func close(_ id: UUID) {
        guard let index = tabs.firstIndex(where: { $0.id == id }) else { return }
        let closed = tabs.remove(at: index)
        if selectedID == id {
            selectedID = tabs.indices.contains(index) ? tabs[index].id : tabs.last?.id
        }
        // Its web view must go too, not just its model.
        onEvict?(closed.id)
        persist()
        onChange?()
    }

    func closeAll() {
        let ids = tabs.map { $0.id }
        tabs.removeAll()
        selectedID = nil
        ids.forEach { onEvict?($0) }
        persist()
        onChange?()
    }

    func update(id: UUID, url: URL, title: String) {
        guard let tab = tabs.first(where: { $0.id == id }) else { return }
        tab.url = url
        tab.title = title
        tab.history.visit(url, title: title)
        persist()
    }

    func apply(config: AppConfig) {
        maxCachedTabs = config.maxCachedTabs
        maxTabHistory = config.maxTabHistory
        evictIfNeeded()
    }

    func restore() {
        let snapshots = snapshotStore.load()
        guard !snapshots.isEmpty else { return }
        for snapshot in snapshots {
            let tab = BrowserTab(id: snapshot.id, historyLimit: maxTabHistory)
            tab.url = snapshot.url.flatMap(URL.init(string:))
            tab.title = snapshot.title
            if let url = tab.url { tab.history.visit(url, title: snapshot.title) }
            tabs.append(tab)
        }
        selectedID = tabs.first?.id
        onChange?()
    }

    /// Oldest tabs beyond the cache limit lose their web view (but not their URL).
    func evictIfNeeded() {
        guard maxCachedTabs > 0, tabs.count > maxCachedTabs else { return }
        var candidates = tabs.sorted { $0.lastAccess > $1.lastAccess }
        if let selected = selectedTab {
            candidates.removeAll { $0.id == selected.id }
            candidates.insert(selected, at: 0)
        }
        let keep = Set(candidates.prefix(maxCachedTabs).map { $0.id })
        for tab in tabs where !keep.contains(tab.id) {
            onEvict?(tab.id)
        }
    }

    private func persist() {
        snapshotStore.save(tabs.map { $0.snapshot })
    }
}
