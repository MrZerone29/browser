import Foundation
import NetworkExtension

/// Shared settings between the app and the DNS proxy extension.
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

    static func save(_ config: AppConfig) {
        let defaults = defaults()
        defaults.set(config.dns.mode == .custom, forKey: enabledKey)
        defaults.set(config.dns.activeServers, forKey: serversKey)
        defaults.set(config.dns.isAdBlockingEnabled, forKey: blockingKey)
    }

    static func loadServers() -> [String] {
        defaults().stringArray(forKey: serversKey) ?? []
    }

    static func loadBlocking() -> Bool {
        defaults().object(forKey: blockingKey) as? Bool ?? true
    }
}

/// NEDNSProxyProvider that answers DNS queries with our DoH resolver, so the
/// whole device uses 1.1.1.1 (or the configured server) with ad blocking.
final class DNSProxyProvider: NEDNSProxyProvider {
    private var resolver: DNSResolver?
    private let queue = DispatchQueue(label: "com.prisma.dnsproxy", qos: .userInitiated)

    override func startProxy(options: [String: Any]? = nil, completionHandler: @escaping (Error?) -> Void) {
        let servers = DNSProxySettings.loadServers()
        let matcher = DNSProxySettings.loadBlocking()
            ? DomainMatcher(BundledBlocklist.domains)
            : DomainMatcher()
        resolver = DNSResolver(servers: servers.isEmpty ? [DNSResolver.defaultServer] : servers, matcher: matcher)
        completionHandler(nil)
    }

    override func stopProxy(with reason: NEProviderStopReason, completionHandler: @escaping () -> Void) {
        resolver = nil
        completionHandler()
    }

    override func handleNewFlow(_ flow: NEAppProxyFlow) -> Bool {
        // Only UDP DNS flows are proxied; everything else falls back to the system.
        guard let udp = flow as? NEAppProxyUDPFlow, resolver != nil else { return false }

        udp.readDatagrams { [weak self] datagrams, endpoints, error in
            guard let self = self, error == nil, let datagrams = datagrams,
                  let endpoints = endpoints, !datagrams.isEmpty else {
                udp.closeReadWithError(error)
                return
            }
            self.answer(datagrams, from: endpoints, on: udp)
        }
        return true
    }

    /// Resolves every datagram concurrently (each DoH call blocks its thread)
    /// and writes the replies back in the original order once all are done.
    private func answer(_ datagrams: [Data], from endpoints: [NWHostEndpoint], on udp: NEAppProxyUDPFlow) {
        guard let resolver = resolver else {
            udp.closeWriteWithError(nil)
            return
        }
        let group = DispatchGroup()
        let collector = ReplyCollector(count: datagrams.count)
        let work = DispatchQueue(label: "com.prisma.dnsproxy.resolve", attributes: .concurrent)

        for (index, datagram) in datagrams.enumerated() {
            group.enter()
            work.async {
                collector.store(resolver.handleRawQuery(datagram), at: index)
                group.leave()
            }
        }

        group.notify(queue: queue) {
            var responses: [Data] = []
            var responseEndpoints: [NWHostEndpoint] = []
            for (index, reply) in collector.replies.enumerated() {
                guard let reply = reply, !reply.isEmpty, endpoints.indices.contains(index) else { continue }
                responses.append(reply)
                responseEndpoints.append(endpoints[index])
            }
            guard !responses.isEmpty else {
                udp.closeWriteWithError(nil)
                return
            }
            udp.writeDatagrams(responses, sentBy: responseEndpoints) { writeError in
                udp.closeWriteWithError(writeError)
            }
        }
    }
}

/// Thread-safe slot array for replies resolved on concurrent queues.
private final class ReplyCollector {
    private let lock = NSLock()
    private(set) var replies: [Data?]

    init(count: Int) {
        replies = [Data?](repeating: nil, count: count)
    }

    func store(_ reply: Data?, at index: Int) {
        lock.lock()
        defer { lock.unlock() }
        guard replies.indices.contains(index) else { return }
        replies[index] = reply
    }
}
