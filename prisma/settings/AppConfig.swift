import Foundation

struct DNSConfig: Equatable, Codable {
    enum Mode: String, CaseIterable, Codable {
        case automatic
        case custom

        var title: String {
            switch self {
            case .automatic: return "Automatic (system DNS)"
            case .custom: return "Custom DNS over HTTPS"
            }
        }
    }

    var mode: Mode = .custom
    var primaryServer: String = "https://cloudflare-dns.com/dns-query"
    var secondaryServer: String = "https://dns.google/dns-query"
    var blockAds: Bool = true
    var blockTrackers: Bool = true
    var blockMalware: Bool = true

    static let cloudflare = "https://cloudflare-dns.com/dns-query"
    static let google = "https://dns.google/dns-query"
    static let quad9 = "https://dns.quad9.net/dns-query"
    static let adGuard = "https://dns.adguard-dns.com/dns-query"

    /// Servers actually used, primary first, de-duplicated and validated.
    var activeServers: [String] {
        guard mode == .custom else { return [] }
        var seen = Set<String>()
        return [primaryServer, secondaryServer].compactMap { raw in
            let value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !value.isEmpty, DNSConfig.isValidServerURL(value), seen.insert(value).inserted else { return nil }
            return value
        }
    }

    static func isValidServerURL(_ string: String) -> Bool {
        guard let url = URL(string: string), let scheme = url.scheme?.lowercased(),
              scheme == "https" || scheme == "http", url.host?.isEmpty == false else { return false }
        return true
    }

    var isAdBlockingEnabled: Bool { blockAds || blockTrackers || blockMalware }
}

struct SearchEngine: Equatable {
    let name: String
    let template: String

    func url(for query: String) -> URL? {
        // .urlQueryAllowed leaves "&", "+", "=" and "#" intact, which would
        // split a search like "a&b" into separate query parameters.
        var allowed = CharacterSet.urlQueryAllowed
        allowed.remove(charactersIn: "&=+#?")
        let encoded = query.addingPercentEncoding(withAllowedCharacters: allowed) ?? query
        return URL(string: template.replacingOccurrences(of: "{query}", with: encoded))
    }

    static let duckDuckGo = SearchEngine(name: "DuckDuckGo", template: "https://duckduckgo.com/?q={query}")
    static let google = SearchEngine(name: "Google", template: "https://www.google.com/search?q={query}")
    static let bing = SearchEngine(name: "Bing", template: "https://www.bing.com/search?q={query}")
    static let brave = SearchEngine(name: "Brave", template: "https://search.brave.com/search?q={query}")

    static let all: [SearchEngine] = [.duckDuckGo, .google, .bing, .brave]

    static func named(_ name: String?) -> SearchEngine {
        all.first { $0.name == name } ?? .duckDuckGo
    }
}

struct AppConfig: Equatable, Codable {
    var dns = DNSConfig()
    var searchEngineName: String = SearchEngine.duckDuckGo.name
    var javaScriptEnabled: Bool = true
    var userScriptsEnabled: Bool = true
    var desktopSiteByDefault: Bool = false
    var maxCachedTabs: Int = 3
    var maxTabHistory: Int = 100
    var homePage: String = "about:home"
    /// Extra zoom on top of the user's pinch gestures, as a multiplier.
    var pageZoom: Double = 1.0
    var toolbarAtTop: Bool = false
    /// Chrome slides away while scrolling and returns on a downward swipe.
    var hideChromeWhileScrolling: Bool = true

    var searchEngine: SearchEngine { SearchEngine.named(searchEngineName) }

    static let maxCachedTabsRange = 1...6
    static let maxTabHistoryRange = 20...500
    static let pageZoomRange = 0.5...3.0

    mutating func zoomBy(_ factor: Double) {
        pageZoom = min(max(pageZoom * factor, AppConfig.pageZoomRange.lowerBound),
                       AppConfig.pageZoomRange.upperBound)
    }
}

protocol ConfigStoring: AnyObject {
    func load() -> AppConfig
    func save(_ config: AppConfig)
}

final class UserDefaultsConfigStore: ConfigStoring {
    private let defaults: UserDefaults
    private let key = "app.config.v1"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func load() -> AppConfig {
        guard let data = defaults.data(forKey: key),
              let decoded = try? JSONDecoder().decode(AppConfig.self, from: data) else {
            return AppConfig()
        }
        return decoded
    }

    func save(_ config: AppConfig) {
        guard let data = try? JSONEncoder().encode(config) else { return }
        defaults.set(data, forKey: key)
    }
}
