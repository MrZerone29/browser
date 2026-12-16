// Minimal WebKit surface used by Prisma, for Linux type-checking only.
#if !canImport(WebKit)
import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
import UIKit

public class WKWebViewConfiguration: NSObject {
    public var userContentController = WKUserContentController()
    public var processPool = WKProcessPool()
    public var websiteDataStore = WKWebsiteDataStore.default()
    public var defaultWebpagePreferences = WKWebpagePreferences()
    public var preferences = WKPreferences()
    public var applicationNameForUserAgent: String?
    public var suppressesIncrementalRendering = false
    public var allowsInlineMediaPlayback = false
    public var mediaTypesRequiringUserActionForPlayback = WKAudiovisualMediaTypes()
    public var setURLSchemeHandler: AnyObject?
    public override init() { super.init() }
}
public struct WKAudiovisualMediaTypes: OptionSet {
    public let rawValue: UInt
    public init(rawValue: UInt) { self.rawValue = rawValue }
    public static let audio = WKAudiovisualMediaTypes(rawValue: 1 << 0)
    public static let video = WKAudiovisualMediaTypes(rawValue: 1 << 1)
}
public class WKProcessPool: NSObject {}
public class WKPreferences: NSObject {
    public var javaScriptCanOpenWindowsAutomatically = false
    public var isFraudulentWebsiteWarningEnabled = true
}
public class WKWebpagePreferences: NSObject {
    public var allowsContentJavaScript = true
    public var preferredContentMode = WKWebpagePreferences.ContentMode.recommended
    public enum ContentMode { case recommended, desktop, mobile }
}
public class WKUserContentController: NSObject {
    public func addUserScript(_ userScript: WKUserScript) {}
    public func add(_ contentRuleList: WKContentRuleList) {}
    public func add(_ scriptMessageHandler: WKScriptMessageHandler, name: String) {}
    public func removeScriptMessageHandler(forName name: String) {}
    public func removeAllUserScripts() {}
    public func removeAllScriptMessageHandlers() {}
}
public class WKUserScript: NSObject {
    public enum InjectionTime { case atDocumentStart, atDocumentEnd }
    public enum ContentWorld { case page, defaultClient }
    public init(source: String, injectionTime: InjectionTime, forMainFrameOnly: Bool) {}
    public init(source: String, injectionTime: InjectionTime, forMainFrameOnly: Bool, in contentWorld: ContentWorld) {}
}
public protocol WKScriptMessageHandler: AnyObject {
    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage)
}
public class WKScriptMessage: NSObject {
    public var name: String = ""
    public var body: Any = ""
    public weak var webView: WKWebView?
}
public class WKWebsiteDataStore: NSObject {
    public static func `default`() -> WKWebsiteDataStore { WKWebsiteDataStore() }
    public static func nonPersistent() -> WKWebsiteDataStore { WKWebsiteDataStore() }
    public var isPersistent: Bool { true }
    public static func allWebsiteDataTypes() -> Set<String> { [] }
    public func fetchDataRecords(ofTypes dataTypes: Set<String>, completionHandler: @escaping ([WKWebsiteDataRecord]) -> Void) {}
    public func removeData(ofTypes dataTypes: Set<String>, modifiedSince date: Date, completionHandler: @escaping () -> Void) {}
    public func removeData(ofTypes dataTypes: Set<String>, for dataRecords: [WKWebsiteDataRecord], completionHandler: @escaping () -> Void) {}
    public func httpCookieStore() -> WKHTTPCookieStore { WKHTTPCookieStore() }
}
public class WKWebsiteDataRecord: NSObject {
    public var displayName: String = ""
    public var dataTypes: Set<String> = []
}
public class WKHTTPCookieStore: NSObject {
    public func getAllCookies(_ completionHandler: @escaping ([HTTPCookie]) -> Void) {}
    public func deleteAllCookies(completionHandler: @escaping () -> Void) {}
}
public let WKWebsiteDataTypeMemoryCache = "memoryCache"
public let WKWebsiteDataTypeDiskCache = "diskCache"
public let WKWebsiteDataTypeOfflineWebApplicationCache = "offlineWebApplicationCache"
public let WKWebsiteDataTypeCookies = "cookies"
public let WKWebsiteDataTypeSessionStorage = "sessionStorage"
public let WKWebsiteDataTypeLocalStorage = "localStorage"
public let WKWebsiteDataTypeIndexedDBDatabases = "indexedDB"
public let WKWebsiteDataTypeWebSQLDatabases = "webSQL"
public let WKWebsiteDataTypeFetchCache = "fetchCache"
public let WKWebsiteDataTypeServiceWorkerRegistrations = "serviceWorker"

public class WKContentRuleList: NSObject {
    public var identifier: String = ""
}
public class WKContentRuleListStore: NSObject {
    public static func `default`() -> WKContentRuleListStore? { WKContentRuleListStore() }
    public func compileContentRuleList(forIdentifier identifier: String, encodedContentRuleList: String,
                                       completionHandler: @escaping (WKContentRuleList?, Error?) -> Void) {}
    public func lookUpContentRuleList(forIdentifier identifier: String,
                                      completionHandler: @escaping (WKContentRuleList?, Error?) -> Void) {}
    public func removeContentRuleList(forIdentifier identifier: String, completionHandler: ((Error?) -> Void)? = nil) {}
}
public class WKContentWorld: NSObject {
    public static let page = WKContentWorld()
    public static let defaultClient = WKContentWorld()
}

public class WKWebView: UIView {
    public init(frame: CGRect, configuration: WKWebViewConfiguration) { super.init() }
    public required init?(coder: NSCoder) { super.init() }
    public var configuration: WKWebViewConfiguration { WKWebViewConfiguration() }
    public var navigationDelegate: WKNavigationDelegate?
    public var uiDelegate: WKUIDelegate?
    public var title: String?
    public var url: URL?
    public var isLoading: Bool { false }
    public var estimatedProgress: Double { 0 }
    public var canGoBack: Bool { false }
    public var canGoForward: Bool { false }
    public var customUserAgent: String?
    public var allowsBackForwardNavigationGestures = false
    public var allowsLinkPreview = true
    public var scrollView: UIScrollView { UIScrollView() }
    public var backForwardList: WKBackForwardList { WKBackForwardList() }
    public func load(_ request: URLRequest) -> WKNavigation? { nil }
    public func loadFileURL(_ url: URL, allowingReadAccessTo readAccessURL: URL) -> WKNavigation? { nil }
    public func loadHTMLString(_ string: String, baseURL: URL?) -> WKNavigation? { nil }
    public func reload() -> WKNavigation? { nil }
    public func reloadFromOrigin() -> WKNavigation? { nil }
    public func stopLoading() {}
    public func goBack() -> WKNavigation? { nil }
    public func goForward() -> WKNavigation? { nil }
    public func go(to item: WKBackForwardListItem) -> WKNavigation? { nil }
    public func evaluateJavaScript(_ javaScriptString: String, completionHandler: ((Any?, Error?) -> Void)? = nil) {}
    public func evaluateJavaScript(_ javaScriptString: String, in frame: WKFrameInfo?, in contentWorld: WKContentWorld,
                                   completionHandler: ((Result<Any, Error>) -> Void)? = nil) {}
    public func setMagnification(_ magnification: CGFloat, centeredAt center: CGPoint) {}
    public var isFindInteractionEnabled = false
    public var pageZoom: CGFloat = 1
    public func find(_ string: String, configuration: WKFindConfiguration,
                     completionHandler: @escaping (WKFindResult) -> Void) {
        completionHandler(WKFindResult())
    }
}
public class WKFindConfiguration: NSObject {
    public var backwards = false
    public var caseSensitive = false
    public var wraps = true
    public override init() { super.init() }
}
public class WKFindResult: NSObject {
    public var matchFound = false
    public override init() { super.init() }
}
public extension WKWebView {
    var findInteraction: AnyObject? { nil }
}
public class UIScrollView: UIView {
    public enum ContentInsetAdjustmentBehavior { case automatic, never, always, scrollableAxes }
    public var delegate: UIScrollViewDelegate?
    public var contentInset = UIEdgeInsets()
    public var contentOffset = CGPoint()
    public var panGestureRecognizer: UIPanGestureRecognizer { UIPanGestureRecognizer() }
    public var refreshControl: UIRefreshControl?
    public var isPagingEnabled = false
    public var contentInsetAdjustmentBehavior: ContentInsetAdjustmentBehavior = .never
}
public protocol UIScrollViewDelegate: AnyObject {
    func scrollViewDidScroll(_ scrollView: UIScrollView)
    func scrollViewWillBeginDragging(_ scrollView: UIScrollView)
    func scrollViewDidEndDragging(_ scrollView: UIScrollView, willDecelerate decelerate: Bool)
}
public extension UIScrollViewDelegate {
    func scrollViewDidScroll(_ scrollView: UIScrollView) {}
    func scrollViewWillBeginDragging(_ scrollView: UIScrollView) {}
    func scrollViewDidEndDragging(_ scrollView: UIScrollView, willDecelerate decelerate: Bool) {}
}
public class WKBackForwardList: NSObject {
    public var currentItem: WKBackForwardListItem?
    public var backItem: WKBackForwardListItem?
    public var forwardItem: WKBackForwardListItem?
}
public class WKBackForwardListItem: NSObject {
    public var url: URL = URL(string: "about:blank")!
    public var title: String?
}
public class WKNavigation: NSObject {}
public class WKFrameInfo: NSObject {}
public protocol WKNavigationDelegate: AnyObject {
    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!)
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!)
    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error)
    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error)
    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void)
}
public extension WKNavigationDelegate {
    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {}
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {}
    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {}
    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {}
    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {}
}
public enum WKNavigationActionPolicy { case allow, cancel, download }
public class WKNavigationAction: NSObject {
    public var request: URLRequest = URLRequest(url: URL(string: "about:blank")!)
    public var targetFrame: WKFrameInfo?
    public var navigationType: WKNavigationType = .other
    public var sourceFrame: WKFrameInfo?
}
public enum WKNavigationType { case linkActivated, formSubmitted, backForward, reload, formResubmitted, other }
public protocol WKUIDelegate: AnyObject {
    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView?
    func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping () -> Void)
    func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (Bool) -> Void)
    func webView(_ webView: WKWebView, runJavaScriptTextInputPanelWithPrompt prompt: String,
                 defaultText: String?, initiatedByFrame frame: WKFrameInfo,
                 completionHandler: @escaping (String?) -> Void)
}
public extension WKUIDelegate {
    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? { nil }
    func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping () -> Void) { completionHandler() }
    func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (Bool) -> Void) { completionHandler(false) }
    func webView(_ webView: WKWebView, runJavaScriptTextInputPanelWithPrompt prompt: String,
                 defaultText: String?, initiatedByFrame frame: WKFrameInfo,
                 completionHandler: @escaping (String?) -> Void) { completionHandler(nil) }
}
public class WKWindowFeatures: NSObject {}
public class WKWebpagePreferencesObject: NSObject {}
#endif
