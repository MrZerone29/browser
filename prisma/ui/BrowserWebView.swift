import UIKit
import WebKit

/// A web view plus the native state the browser needs to observe it.
final class BrowserWebView: NSObject {
    let webView: WKWebView
    let tabID: UUID
    var onTitleChange: ((String) -> Void)?
    var onURLChange: ((URL) -> Void)?
    var onLoadingChange: ((Bool, Double) -> Void)?
    var onCanGoBackForward: ((Bool, Bool) -> Void)?

    init(webView: WKWebView, tabID: UUID) {
        self.webView = webView
        self.tabID = tabID
    }

    func startObserving() {
        webView.addObserver(self, forKeyPath: #keyPath(WKWebView.title), options: [.new], context: nil)
        webView.addObserver(self, forKeyPath: #keyPath(WKWebView.url), options: [.new], context: nil)
        webView.addObserver(self, forKeyPath: #keyPath(WKWebView.estimatedProgress), options: [.new], context: nil)
        webView.addObserver(self, forKeyPath: #keyPath(WKWebView.isLoading), options: [.new], context: nil)
        webView.addObserver(self, forKeyPath: #keyPath(WKWebView.canGoBack), options: [.new], context: nil)
        webView.addObserver(self, forKeyPath: #keyPath(WKWebView.canGoForward), options: [.new], context: nil)
    }

    func stopObserving() {
        for key in [#keyPath(WKWebView.title), #keyPath(WKWebView.url), #keyPath(WKWebView.estimatedProgress),
                    #keyPath(WKWebView.isLoading), #keyPath(WKWebView.canGoBack), #keyPath(WKWebView.canGoForward)] {
            webView.removeObserver(self, forKeyPath: key)
        }
    }

    /// The web view keeps its own back/forward list for same-tab navigation,
    /// but it is never persisted, so closing the tab discards it.
    func load(_ url: URL) {
        _ = webView.load(URLRequest(url: url, cachePolicy: .useProtocolCachePolicy, timeoutInterval: 30))
    }

    override func observeValue(forKeyPath keyPath: String?, of object: Any?, change: [NSKeyValueChangeKey: Any]?, context: UnsafeMutableRawPointer?) {
        switch keyPath {
        case #keyPath(WKWebView.title):
            onTitleChange?(webView.title ?? "")
        case #keyPath(WKWebView.url):
            if let url = webView.url { onURLChange?(url) }
        case #keyPath(WKWebView.estimatedProgress), #keyPath(WKWebView.isLoading):
            onLoadingChange?(webView.isLoading, webView.estimatedProgress)
        case #keyPath(WKWebView.canGoBack), #keyPath(WKWebView.canGoForward):
            onCanGoBackForward?(webView.canGoBack, webView.canGoForward)
        default:
            super.observeValue(forKeyPath: keyPath, of: object, change: change, context: context)
        }
    }
}

/// Our own navigation errors (offline, TLS, blocked host, ...) rendered as a
/// lightweight inline page instead of a network request.
enum ErrorPage {
    static func html(title: String, message: String, url: URL?) -> String {
        let host = url?.host ?? ""
        return """
        <!doctype html><html><head><meta charset="utf-8">
        <meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
        <style>
        :root { color-scheme: light dark; }
        body { font: 16px -apple-system, system-ui; margin: 0; padding: 56px 24px; display: flex;
               flex-direction: column; align-items: center; justify-content: center; min-height: 60vh;
               text-align: center; background: #0e1116; color: #e6edf6; }
        h1 { font-size: 22px; margin: 0 0 8px; }
        p { color: #9fb0c6; max-width: 420px; line-height: 1.45; }
        .host { font-family: ui-monospace, monospace; color: #6fd3ff; word-break: break-all; }
        button { margin-top: 24px; padding: 12px 22px; border-radius: 12px; border: 0;
                 background: #1d9bf0; color: white; font-size: 16px; font-weight: 600; }
        </style></head><body>
        <h1>\(escape(title))</h1>
        <p>\(escape(message))</p>
        <p class="host">\(escape(host))</p>
        <button onclick="location.reload()">Try again</button>
        </body></html>
        """
    }

    static func title(for error: Error) -> (String, String) {
        let nsError = error as NSError
        if nsError.domain == NSURLErrorDomain {
            switch nsError.code {
            case NSURLErrorNotConnectedToInternet:
                return ("You're offline", "Check your Wi-Fi or cellular connection and try again.")
            case NSURLErrorCannotFindHost, NSURLErrorDNSLookupFailed:
                return ("Server not found", "The address could not be resolved.")
            case NSURLErrorTimedOut:
                return ("Timed out", "The server took too long to respond.")
            case NSURLErrorSecureConnectionFailed, NSURLErrorServerCertificateUntrusted:
                return ("Connection is not private", "The site's certificate could not be verified.")
            case NSURLErrorCancelled:
                return ("Cancelled", "")
            default:
                return ("Can't open this page", nsError.localizedDescription)
            }
        }
        return ("Can't open this page", nsError.localizedDescription)
    }

    static func escape(_ text: String) -> String {
        text.replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
    }
}
