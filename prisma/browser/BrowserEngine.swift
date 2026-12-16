import Foundation
import WebKit

/// Builds configured web views and turns the domain blocklist into a WebKit
/// content rule list (works from iOS 15, unlike network-level filtering).
final class BrowserEngine {
    static let shared = BrowserEngine()

    private let processPool = WKProcessPool()
    private var ruleList: WKContentRuleList?
    private var ruleListSignature: Int = 0
    private let ruleListStore = WKContentRuleListStore.default()
    private var config = AppConfig()
    private var blocklistMatcher = DomainMatcher()

    /// One persistent store for the whole app so cookies and logins survive
    /// launches, while no browsing history is ever written by us.
    let dataStore = WKWebsiteDataStore.default()

    private init() {}

    func apply(config: AppConfig, matcher: DomainMatcher) {
        self.config = config
        self.blocklistMatcher = matcher
    }

    func makeWebView(configuration: WKWebViewConfiguration? = nil) -> WKWebView {
        let conf = configuration ?? baseConfiguration()
        let webView = WKWebView(frame: .zero, configuration: conf)
        webView.allowsBackForwardNavigationGestures = true
        webView.allowsLinkPreview = true
        webView.scrollView.contentInsetAdjustmentBehavior = .automatic
        webView.enableFindInteractionIfAvailable()
        return webView
    }

    func baseConfiguration(scripts: [UserScript] = [], gmStoreJSON: String = "{}") -> WKWebViewConfiguration {
        let conf = WKWebViewConfiguration()
        conf.processPool = processPool
        conf.websiteDataStore = dataStore
        conf.defaultWebpagePreferences.allowsContentJavaScript = config.javaScriptEnabled
        conf.preferences.javaScriptCanOpenWindowsAutomatically = false
        conf.preferences.isFraudulentWebsiteWarningEnabled = true
        conf.suppressesIncrementalRendering = false
        conf.allowsInlineMediaPlayback = true
        conf.mediaTypesRequiringUserActionForPlayback = .audio
        conf.applicationNameForUserAgent = "Prisma/1.0"

        if let list = ruleList, config.dns.isAdBlockingEnabled {
            conf.userContentController.add(list)
        }

        let injection = UserScriptParser.compose(scripts, documentStart: true, gmStoreJSON: gmStoreJSON)
        if config.userScriptsEnabled && !injection.isEmpty {
            conf.userContentController.addUserScript(
                WKUserScript(source: injection, injectionTime: .atDocumentStart, forMainFrameOnly: false))
        }
        let lateInjection = UserScriptParser.compose(scripts, documentStart: false, gmStoreJSON: gmStoreJSON)
        if config.userScriptsEnabled && !lateInjection.isEmpty {
            conf.userContentController.addUserScript(
                WKUserScript(source: lateInjection, injectionTime: .atDocumentEnd, forMainFrameOnly: false))
        }

        if config.desktopSiteByDefault {
            conf.defaultWebpagePreferences.preferredContentMode = .desktop
        }
        return conf
    }

    /// Compiles (and caches) the ad-blocking rules. Called when settings change.
    func updateContentBlocker(completion: ((Bool) -> Void)? = nil) {
        let matcher = blocklistMatcher
        guard config.dns.isAdBlockingEnabled && !matcher.isEmpty else {
            ruleList = nil
            completion?(true)
            return
        }
        let domains = matcher.domains.sorted()
        // Hasher is randomly seeded per process, which would give a new
        // identifier on every launch and force a recompile each time.
        let signature = Int(bitPattern: UInt(truncatingIfNeeded: BrowserEngine.stableHash(domains.joined(separator: "\n"))))
        if signature == ruleListSignature, ruleList != nil {
            completion?(true)
            return
        }

        let json = BrowserEngine.ruleListJSON(domains: domains)
        let identifier = "prisma-blocker-\(abs(signature))"
        ruleListStore?.lookUpContentRuleList(forIdentifier: identifier) { [weak self] list, _ in
            if let list = list {
                self?.ruleList = list
                self?.ruleListSignature = signature
                completion?(true)
                return
            }
            self?.ruleListStore?.compileContentRuleList(forIdentifier: identifier, encodedContentRuleList: json) { list, error in
                DispatchQueue.main.async {
                    self?.ruleList = list
                    self?.ruleListSignature = list == nil ? 0 : signature
                    if let error = error {
                        Log.browser.error("content blocker compile failed: \(error.localizedDescription)")
                    }
                    completion?(list != nil)
                }
            }
        }
    }

    /// FNV-1a, so the identifier is identical across launches.
    static func stableHash(_ string: String) -> UInt64 {
        var hash: UInt64 = 0xcbf2_9ce4_8422_2325
        for byte in string.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x1000_0000_01b3
        }
        return hash
    }

    /// WebKit caps rule lists, so rules are split into url-filter chunks.
    static func ruleListJSON(domains: [String]) -> String {
        var rules: [[String: Any]] = []
        for domain in domains {
            let escaped = domain.replacingOccurrences(of: ".", with: "\\.")
            rules.append([
                "trigger": [
                    "url-filter": "^[^:]+://([^/]+\\.)?\(escaped)[/:]",
                    "resource-type": ["document", "image", "style-sheet", "script", "font", "media",
                                      "raw", "svg-document", "popup", "ping", "fetch", "websocket"]
                ],
                "action": ["type": "block"]
            ])
        }
        guard let data = try? JSONSerialization.data(withJSONObject: rules), let json = String(data: data, encoding: .utf8) else {
            return "[]"
        }
        return json
    }

    /// Host-level check used when a navigation fails, so a blocked host gets a
    /// clearer message than a generic network error.
    func isBlocked(_ url: URL?) -> Bool {
        guard config.dns.isAdBlockingEnabled, let url = url, let host = url.host else { return false }
        return blocklistMatcher.matches(host)
    }

    /// Clears caches for the web views without touching cookies or logins.
    func clearCaches(completion: (() -> Void)? = nil) {
        let types: Set<String> = [
            WKWebsiteDataTypeMemoryCache,
            WKWebsiteDataTypeDiskCache,
            WKWebsiteDataTypeOfflineWebApplicationCache
        ]
        dataStore.removeData(ofTypes: types, modifiedSince: .distantPast) {
            completion?()
        }
    }

    func clearCookiesAndSiteData(completion: (() -> Void)? = nil) {
        let types = WKWebsiteDataStore.allWebsiteDataTypes()
        dataStore.removeData(ofTypes: types, modifiedSince: .distantPast) {
            DispatchQueue.main.async { completion?() }
        }
    }
}

private extension WKWebView {
    func enableFindInteractionIfAvailable() {
        if #available(iOS 16.0, *) {
            isFindInteractionEnabled = true
        }
    }
}

enum Log {
    static let browser = Logger(category: "browser")
    static let dns = Logger(category: "dns")
}

struct Logger {
    let category: String

    func error(_ message: String) {
        #if DEBUG
        print("[\(category)] ERROR \(message)")
        #endif
    }

    func info(_ message: String) {
        #if DEBUG
        print("[\(category)] \(message)")
        #endif
    }
}
