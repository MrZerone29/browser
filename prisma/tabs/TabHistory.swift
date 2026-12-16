import Foundation

/// One entry of a tab's private back/forward list. Page titles come from the
/// web view so the history UI does not need extra network requests.
struct HistoryEntry: Equatable {
    var url: URL
    var title: String
}

/// In-memory history for a single tab. It is intentionally never written to
/// disk: closing the tab discards it, and tabs restored after an app launch
/// start with a single entry.
final class TabHistory {
    private(set) var entries: [HistoryEntry] = []
    private(set) var currentIndex: Int = -1
    private let limit: Int

    init(limit: Int = 100) {
        self.limit = max(2, limit)
    }

    var current: HistoryEntry? {
        entries.indices.contains(currentIndex) ? entries[currentIndex] : nil
    }

    var canGoBack: Bool { currentIndex > 0 }
    var canGoForward: Bool { currentIndex >= 0 && currentIndex < entries.count - 1 }

    func visit(_ url: URL, title: String = "") {
        guard url.absoluteString != current?.url.absoluteString else {
            if !title.isEmpty, entries.indices.contains(currentIndex) {
                entries[currentIndex].title = title
            }
            return
        }
        if currentIndex < entries.count - 1 {
            entries.removeSubrange((currentIndex + 1)...)
        }
        entries.append(HistoryEntry(url: url, title: title))
        if entries.count > limit {
            entries.removeFirst(entries.count - limit)
        }
        currentIndex = entries.count - 1
    }

    func updateTitle(_ title: String) {
        guard !title.isEmpty, entries.indices.contains(currentIndex) else { return }
        entries[currentIndex].title = title
    }

    func back() -> HistoryEntry? {
        guard canGoBack else { return nil }
        currentIndex -= 1
        return current
    }

    func forward() -> HistoryEntry? {
        guard canGoForward else { return nil }
        currentIndex += 1
        return current
    }

    func clear() {
        entries.removeAll()
        currentIndex = -1
    }
}
