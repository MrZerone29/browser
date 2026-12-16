import Foundation

/// Persistent (non-private) tab descriptor. Only the current URL is kept so a
/// relaunched app can restore tabs; the back/forward stack is not persisted.
struct TabSnapshot: Codable, Equatable {
    var id: UUID
    var url: String?
    var title: String

    init(id: UUID = UUID(), url: String? = nil, title: String = "") {
        self.id = id
        self.url = url
        self.title = title
    }
}

protocol TabSnapshotStoring: AnyObject {
    func load() -> [TabSnapshot]
    func save(_ snapshots: [TabSnapshot])
}

final class UserDefaultsTabSnapshotStore: TabSnapshotStoring {
    private let defaults: UserDefaults
    private let key = "tabs.snapshot.v1"
    private let limit: Int

    init(defaults: UserDefaults = .standard, limit: Int = 12) {
        self.defaults = defaults
        self.limit = limit
    }

    func load() -> [TabSnapshot] {
        guard let data = defaults.data(forKey: key),
              let decoded = try? JSONDecoder().decode([TabSnapshot].self, from: data) else {
            return []
        }
        return Array(decoded.prefix(limit))
    }

    func save(_ snapshots: [TabSnapshot]) {
        guard let data = try? JSONEncoder().encode(Array(snapshots.prefix(limit))) else { return }
        defaults.set(data, forKey: key)
    }
}

/// One live tab's state: its private history and current page. The web view
/// itself is owned by the UI layer and keyed by `id`, keeping this model
/// platform independent and testable.
final class BrowserTab {
    let id: UUID
    let history: TabHistory
    var title: String = ""
    var url: URL?
    var lastAccess: Date = Date()

    init(id: UUID = UUID(), historyLimit: Int = 100) {
        self.id = id
        self.history = TabHistory(limit: historyLimit)
    }

    var snapshot: TabSnapshot {
        TabSnapshot(id: id, url: url?.absoluteString, title: title)
    }
}
