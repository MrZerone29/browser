import Foundation
import NetworkExtension

/// Starts/stops the system DNS proxy extension that routes DNS through our
/// DoH resolver with ad blocking.
final class DNSProxyManager {
    static let shared = DNSProxyManager()

    private var manager: NEDNSProxyManager?

    enum State: Equatable {
        case unknown
        case disabled
        case enabled
        case error(String)

        var label: String {
            switch self {
            case .unknown: return "Unknown"
            case .disabled: return "Off"
            case .enabled: return "On"
            case .error(let message): return "Error: \(message)"
            }
        }
    }

    private(set) var state: State = .unknown
    var onChange: ((State) -> Void)?

    func load() {
        guard let manager = NEDNSProxyManager.shared() else {
            update(.error("DNS proxy unavailable"))
            return
        }
        manager.loadFromPreferences { [weak self] error in
            guard let self = self else { return }
            if let error = error {
                self.update(.error(error.localizedDescription))
                return
            }
            self.manager = manager
            self.update(manager.isEnabled ? .enabled : .disabled)
        }
    }

    func setEnabled(_ enabled: Bool, completion: ((State) -> Void)? = nil) {
        guard let manager = NEDNSProxyManager.shared() else {
            update(.error("DNS proxy unavailable"))
            completion?(state)
            return
        }
        manager.loadFromPreferences { [weak self] error in
            guard let self = self else { return }
            guard error == nil else {
                self.update(.error(error!.localizedDescription))
                completion?(self.state)
                return
            }
            self.manager = manager
            let provider = NEDNSProxyProviderProtocol()
            provider.providerBundleIdentifier = DNSProxySettings.providerBundleIdentifier
            provider.serverAddress = DNSProxySettings.loadServers().first ?? DNSResolver.defaultServer
            provider.username = "prisma"
            manager.localizedDescription = "Prisma DNS"
            manager.providerProtocol = provider
            manager.isEnabled = enabled
            manager.saveToPreferences { saveError in
                if let saveError = saveError {
                    self.update(.error(saveError.localizedDescription))
                } else {
                    self.update(enabled ? .enabled : .disabled)
                }
                completion?(self.state)
            }
        }
    }

    private func update(_ newState: State) {
        state = newState
        DispatchQueue.main.async { [weak self] in
            self?.onChange?(newState)
        }
    }
}
