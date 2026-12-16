// Minimal NetworkExtension surface used by Prisma, for Linux type-checking only.
#if !canImport(NetworkExtension)
import Foundation

public enum NEProviderStopReason: Int {
    case none, userInitiated, providerFailed, noNetworkAvailable, unsatisfiedConfiguration,
         unexpectedConfiguration, idleTimeout, systemSleep, crash, appUpdate
}
open class NEProvider: NSObject {
    open func sleep(completionHandler: @escaping () -> Void) { completionHandler() }
    open func wake() {}
    public var defaultPath: NEPath? { nil }
}
public class NEPath: NSObject {}

open class NEAppProxyProvider: NEProvider {
    open func startProxy(options: [String: Any]?, completionHandler: @escaping (Error?) -> Void) { completionHandler(nil) }
    open func stopProxy(with reason: NEProviderStopReason, completionHandler: @escaping () -> Void) { completionHandler() }
    open func handleNewFlow(_ flow: NEAppProxyFlow) -> Bool { false }
}
open class NEDNSProxyProvider: NEProvider {
    open func startProxy(options: [String: Any]? = nil, completionHandler: @escaping (Error?) -> Void) { completionHandler(nil) }
    open func stopProxy(with reason: NEProviderStopReason, completionHandler: @escaping () -> Void) { completionHandler() }
    open func handleNewFlow(_ flow: NEAppProxyFlow) -> Bool { false }
}
open class NEAppProxyFlow: NSObject {
    open func closeReadWithError(_ error: Error?) {}
    open func closeWriteWithError(_ error: Error?) {}
    public var metaData: NEFlowMetaData? { nil }
}
public final class NEAppProxyUDPFlow: NEAppProxyFlow {
    public func readDatagrams(completionHandler: @escaping ([Data]?, [NWHostEndpoint]?, Error?) -> Void) {}
    public func writeDatagrams(_ datagrams: [Data], sentBy remoteEndpoints: [NWHostEndpoint],
                               completionHandler: @escaping (Error?) -> Void) {}
}
public final class NEAppProxyTCPFlow: NEAppProxyFlow {}
public class NEFlowMetaData: NSObject {
    public var sourceAppIdentifier: String? { nil }
}
open class NWEndpoint: NSObject {}
public final class NWHostEndpoint: NWEndpoint {
    public var hostname: String { "" }
    public var port: String { "" }
    public static func endpoint(hostname: String, port: String) -> NWHostEndpoint { NWHostEndpoint() }
    public override init() { super.init() }
}
open class NEProxySettings: NSObject {}
open class NEDNSProxyManager: NSObject {
    public var isEnabled = false
    public var localizedDescription: String?
    public var providerProtocol: NEDNSProxyProviderProtocol?
    public class func shared() -> NEDNSProxyManager? { NEDNSProxyManager() }
    public class func loadFromPreferences(completionHandler: @escaping (Error?) -> Void) { completionHandler(nil) }
    public func saveToPreferences(completionHandler: ((Error?) -> Void)? = nil) { completionHandler?(nil) }
    public func removeFromPreferences(completionHandler: ((Error?) -> Void)? = nil) { completionHandler?(nil) }
}
open class NEDNSProxyProviderProtocol: NSObject {
    public var providerBundleIdentifier: String?
    public var serverAddress: String?
    public var username: String?
    public var password: String?
    public var providerConfiguration: [String: Any]?
}
#endif
