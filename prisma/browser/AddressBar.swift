import Foundation

/// Turns whatever the user typed in the address bar into a URL: a real
/// address stays as-is, anything else becomes a search.
enum AddressBar {
    static func url(from text: String, engine: SearchEngine) -> URL? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        if trimmed.contains(" ") {
            return engine.url(for: trimmed)
        }
        let lower = trimmed.lowercased()
        if lower == "about:home" || lower == "about:blank" {
            return URL(string: lower)
        }
        if let url = URL(string: trimmed), let scheme = url.scheme?.lowercased(),
           ["http", "https", "file", "about"].contains(scheme), url.host != nil || scheme == "about" || scheme == "file" {
            return url
        }
        if lower.hasPrefix("localhost") || lower.hasPrefix("127.0.0.1") {
            return URL(string: "http://" + trimmed)
        }
        if looksLikeHost(trimmed) {
            return URL(string: "https://" + trimmed)
        }
        return engine.url(for: trimmed)
    }

    static func looksLikeHost(_ text: String) -> Bool {
        guard !text.contains(" ") else { return false }
        let host = text.split(separator: "/").first.map(String.init) ?? text
        let withoutPort = host.split(separator: ":").first.map(String.init) ?? host
        if withoutPort == "localhost" { return true }
        let parts = withoutPort.split(separator: ".")
        guard parts.count >= 2, let tld = parts.last, tld.count >= 2 else { return false }
        return parts.allSatisfy { part in
            !part.isEmpty && part.allSatisfy { $0.isLetter || $0.isNumber || $0 == "-" || $0 == "_" }
        }
    }

    /// Compact text for the address field.
    static func displayText(for url: URL?) -> String {
        guard let url = url else { return "" }
        if url.absoluteString == "about:home" { return "" }
        return url.absoluteString
    }
}
