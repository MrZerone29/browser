import Foundation

/// Shared settings between the app and the DNS proxy extension.
///
/// This file is compiled into both targets, so it must not depend on app-only
/// types: the app converts its `AppConfig` into plain values before saving.
enum DNSProxySettings {
    static let appGroup = "group.com.prisma.browser"
    static let enabledKey = "dnsproxy.enabled"
    static let serversKey = "dnsproxy.servers"
    static let blockingKey = "dnsproxy.blocking"

    /// Must match PRODUCT_BUNDLE_IDENTIFIER of the PrismaDNS extension target.
    static let providerBundleIdentifier = "com.prisma.browser.dnsproxy"

    static func defaults() -> UserDefaults {
        UserDefaults(suiteName: appGroup) ?? .standard
    }

    static func save(enabled: Bool, servers: [String], blocking: Bool) {
        let defaults = defaults()
        defaults.set(enabled, forKey: enabledKey)
        defaults.set(servers, forKey: serversKey)
        defaults.set(blocking, forKey: blockingKey)
    }

    static func isEnabled() -> Bool {
        defaults().bool(forKey: enabledKey)
    }

    static func loadServers() -> [String] {
        defaults().stringArray(forKey: serversKey) ?? []
    }

    static func loadBlocking() -> Bool {
        defaults().object(forKey: blockingKey) as? Bool ?? true
    }
}
