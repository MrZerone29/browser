import UIKit
import WebKit

/// Owns one WKWebView per tab (bounded by the tab cache limit) and keeps the
/// TabManager model in sync with what the web views actually load.
final class TabWebViewHost: NSObject, WKUIDelegate, WKNavigationDelegate, WKScriptMessageHandler {
    let tabManager: TabManager
    private let configStore: ConfigStoring
    private let scriptStore: UserScriptStore
    private let gmStore: GMValueStore
    private var webViews: [UUID: BrowserWebView] = [:]
    private var config: AppConfig

    var onActiveWebViewChange: ((BrowserWebView?) -> Void)?
    var onOpenNewTab: ((URL) -> Void)?

    init(tabManager: TabManager, configStore: ConfigStoring, scriptStore: UserScriptStore, gmStore: GMValueStore) {
        self.tabManager = tabManager
        self.configStore = configStore
        self.scriptStore = scriptStore
        self.gmStore = gmStore
        self.config = configStore.load()
        super.init()
        tabManager.onEvict = { [weak self] id in self?.destroyWebView(for: id) }
        tabManager.onChange = { [weak self] in self?.syncActiveWebView() }
    }

    var activeWebView: BrowserWebView? {
        guard let id = tabManager.selectedID else { return nil }
        return webViews[id]
    }

    func webView(for id: UUID) -> BrowserWebView? { webViews[id] }

    func reloadConfig() {
        config = configStore.load()
        BrowserEngine.shared.apply(config: config, matcher: BlocklistSource.matcher())
        tabManager.apply(config: config)
    }

    @discardableResult
    func ensureWebView(for tab: BrowserTab) -> BrowserWebView {
        if let existing = webViews[tab.id] { return existing }

        let configuration = BrowserEngine.shared.baseConfiguration(
            scripts: scriptStore.scripts, gmStoreJSON: gmStore.jsonForInjection())
        let userContent = configuration.userContentController
        userContent.add(self, name: "prismaGM")
        userContent.add(self, name: "prismaOpenTab")

        let wk = BrowserEngine.shared.makeWebView(configuration: configuration)
        wk.navigationDelegate = self
        wk.uiDelegate = self
        wk.customUserAgent = customUserAgent()

        let refresh = UIRefreshControl()
        refresh.addTarget(self, action: #selector(reloadFromPull(_:)), for: .valueChanged)
        wk.scrollView.refreshControl = refresh

        let browser = BrowserWebView(webView: wk, tabID: tab.id)
        bind(browser, to: tab)
        browser.startObserving()
        webViews[tab.id] = browser
        if let url = tab.url, url.absoluteString != "about:home" {
            browser.load(url)
        }
        return browser
    }

    private func bind(_ browser: BrowserWebView, to tab: BrowserTab) {
        browser.onTitleChange = { [weak self] title in
            guard let self = self, let url = browser.webView.url else { return }
            tab.title = title
            tab.history.updateTitle(title)
            self.tabManager.update(id: tab.id, url: url, title: title)
        }
        browser.onURLChange = { [weak self] url in
            guard let self = self else { return }
            tab.url = url
            self.tabManager.update(id: tab.id, url: url, title: browser.webView.title ?? "")
        }
    }

    private func customUserAgent() -> String {
        let base = config.desktopSiteByDefault
            ? "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Safari/605.1.15"
            : "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1"
        return base + " Prisma/1.0"
    }

    @objc private func reloadFromPull(_ sender: UIRefreshControl) {
        guard let id = tabManager.selectedID, let browser = webViews[id] else {
            sender.endRefreshing()
            return
        }
        _ = browser.webView.reload()
        sender.endRefreshing()
    }

    func destroyWebView(for id: UUID) {
        guard let browser = webViews[id] else { return }
        browser.stopObserving()
        browser.webView.configuration.userContentController.removeAllScriptMessageHandlers()
        browser.webView.stopLoading()
        browser.webView.navigationDelegate = nil
        browser.webView.uiDelegate = nil
        browser.webView.removeFromSuperview()
        webViews[id] = nil
    }

    /// Called after a tab closes; the web view (and its history list) is dropped.
    func closeWebView(for id: UUID) {
        destroyWebView(for: id)
        syncActiveWebView()
    }

    private func syncActiveWebView() {
        guard let tab = tabManager.selectedTab else {
            onActiveWebViewChange?(nil)
            return
        }
        tab.lastAccess = Date()
        let browser = ensureWebView(for: tab)
        tabManager.evictIfNeeded()
        onActiveWebViewChange?(browser)
    }

    // MARK: - WKNavigationDelegate

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        // Re-visiting keeps the entry list in sync with pages that only change
        // their title or fragment after the initial load.
        if let id = tabID(for: webView), let tab = tabManager.tabs.first(where: { $0.id == id }),
           let url = webView.url {
            tab.history.visit(url, title: webView.title ?? "")
        }
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        showError(error, in: webView)
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        showError(error, in: webView)
    }

    private func tabID(for webView: WKWebView) -> UUID? {
        webViews.first { $0.value.webView === webView }?.key
    }

    private func showError(_ error: Error, in webView: WKWebView) {
        let nsError = error as NSError
        guard !(nsError.domain == NSURLErrorDomain && nsError.code == NSURLErrorCancelled) else { return }
        let blocked = BrowserEngine.shared.isBlocked(webView.url)
        let (title, message) = blocked
            ? ("Blocked by your filter", "This site matches an entry in your ad and tracker blocklist.")
            : ErrorPage.title(for: error)
        _ = webView.loadHTMLString(ErrorPage.html(title: title, message: message, url: webView.url), baseURL: nil)
    }

    // MARK: - WKUIDelegate

    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if let url = navigationAction.request.url {
            onOpenNewTab?(url)
        }
        return nil
    }

    func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping () -> Void) {
        let alert = UIAlertController(title: webView.url?.host ?? "This page", message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in completionHandler() })
        topViewController?.present(alert, animated: true)
    }

    func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (Bool) -> Void) {
        let alert = UIAlertController(title: webView.url?.host ?? "This page", message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel) { _ in completionHandler(false) })
        alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in completionHandler(true) })
        topViewController?.present(alert, animated: true)
    }

    func webView(_ webView: WKWebView, runJavaScriptTextInputPanelWithPrompt prompt: String,
                 defaultText: String?, initiatedByFrame frame: WKFrameInfo,
                 completionHandler: @escaping (String?) -> Void) {
        let alert = UIAlertController(title: webView.url?.host ?? "This page", message: prompt, preferredStyle: .alert)
        alert.addTextField { $0.text = defaultText }
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel) { _ in completionHandler(nil) })
        alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in
            completionHandler(alert.textFields?.first?.text)
        })
        topViewController?.present(alert, animated: true)
    }

    var topViewController: UIViewController? {
        let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
        var controller = scene?.windows.first { $0.isKeyWindow }?.rootViewController
        while let presented = controller?.presentedViewController { controller = presented }
        return controller
    }

    // MARK: - WKScriptMessageHandler

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        switch message.name {
        case "prismaGM":
            guard let body = message.body as? [String: Any], let op = body["op"] as? String,
                  let key = body["key"] as? String else { return }
            if op == "set" {
                gmStore.set(key: key, jsonValue: body["value"] as? String ?? "null")
            } else if op == "del" {
                gmStore.remove(key: key)
            }
        case "prismaOpenTab":
            if let text = message.body as? String, let url = URL(string: text) {
                onOpenNewTab?(url)
            }
        default:
            break
        }
    }
}
