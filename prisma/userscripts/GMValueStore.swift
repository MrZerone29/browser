import Foundation

/// Backing store for GM_setValue/GM_getValue, serialized into injected scripts.
final class GMValueStore {
    private let defaults: UserDefaults
    private let key = "gm.values.v1"
    private var values: [String: String]

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.values = defaults.dictionary(forKey: key) as? [String: String] ?? [:]
    }

    /// JSON object literal injected into the page, e.g. {"count":1}.
    func jsonForInjection() -> String {
        var object: [String: Any] = [:]
        for (name, raw) in values {
            if let data = raw.data(using: .utf8),
               let decoded = try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed]) {
                object[name] = decoded
            } else {
                object[name] = raw
            }
        }
        guard let data = try? JSONSerialization.data(withJSONObject: object),
              let json = String(data: data, encoding: .utf8) else { return "{}" }
        return json
    }

    func set(key name: String, jsonValue: String) {
        values[name] = jsonValue
        persist()
    }

    func remove(key name: String) {
        values.removeValue(forKey: name)
        persist()
    }

    func clear() {
        values.removeAll()
        persist()
    }

    private func persist() {
        defaults.set(values, forKey: key)
    }
}
