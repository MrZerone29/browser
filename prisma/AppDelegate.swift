import UIKit
import WebKit

@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        // The DNS proxy extension writes to the shared group; keep the app copy
        // in sync at launch so the extension starts with current settings.
        let store = UserDefaultsConfigStore()
        let config = store.load()
        DNSProxySettings.save(enabled: config.dns.mode == .custom,
                              servers: config.dns.activeServers,
                              blocking: config.dns.isAdBlockingEnabled)
        // Leftover per-tab session storage from a previous launch is dropped;
        // the app itself never stores browsing history.
        WebHistoryCleaner.purgeLeftoverSessionStorage()
        return true
    }

    func application(_ application: UIApplication,
                     configurationForConnecting connectingSceneSession: UISceneSession,
                     options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let configuration = UISceneConfiguration(name: "Default", sessionRole: connectingSceneSession.role)
        configuration.delegateClass = SceneDelegate.self
        return configuration
    }
}

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?
    private var browser: BrowserViewController?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        guard let windowScene = scene as? UIWindowScene else { return }
        let window = UIWindow(windowScene: windowScene)
        let configStore = UserDefaultsConfigStore()
        let scriptStore = UserScriptStore()
        let gmStore = GMValueStore()
        let controller = BrowserViewController(configStore: configStore,
                                              scriptStore: scriptStore, gmStore: gmStore)
        controller.settingsPresenter = SettingsPresenter(configStore: configStore,
                                                         scriptStore: scriptStore, gmStore: gmStore)
        window.rootViewController = UINavigationController(rootViewController: controller)
        window.makeKeyAndVisible()
        self.window = window
        self.browser = controller
    }

}

/// Wraps settings creation so the browser screen does not own stores it never uses.
struct SettingsPresenter {
    let configStore: ConfigStoring
    let scriptStore: UserScriptStore
    let gmStore: GMValueStore

    func makeViewController() -> UIViewController {
        SettingsViewController(configStore: configStore, scriptStore: scriptStore, gmStore: gmStore)
    }
}

enum WebHistoryCleaner {
    /// Back/forward history lives only in each web view's memory and is never
    /// written to disk by the app. Session storage is the one per-tab artifact
    /// WebKit persists, so it is cleared at launch, before any tab loads.
    /// Cookies and logins are a different data type and stay untouched.
    static func purgeLeftoverSessionStorage() {
        let store = WKWebsiteDataStore.default()
        store.fetchDataRecords(ofTypes: [WKWebsiteDataTypeSessionStorage]) { records in
            store.removeData(ofTypes: [WKWebsiteDataTypeSessionStorage], for: records) {}
        }
    }
}
