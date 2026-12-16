import Foundation

/// Parses hosts-file style blocklists ("0.0.0.0 ads.example.com",
/// "||ads.example.com^", or a bare "ads.example.com").
enum BlocklistParser {
    static func parse(_ text: String) -> Set<String> {
        var result = Set<String>()
        text.enumerateLines { line, _ in
            if let host = host(from: line) { result.insert(host) }
        }
        return result
    }

    static func host(from line: String) -> String? {
        var body = line
        if let hash = body.firstIndex(of: "#") { body = String(body[..<hash]) }
        body = body.trimmingCharacters(in: .whitespaces)
        guard !body.isEmpty else { return nil }

        if body.hasPrefix("||") {
            body = String(body.dropFirst(2))
            if let caret = body.firstIndex(of: "^") { body = String(body[..<caret]) }
            return normalize(body)
        }

        let fields = body.split(whereSeparator: { $0 == " " || $0 == "\t" })
        guard fields.count >= 2 else {
            // adblock-style or bare domain: reject anything with path/selector syntax.
            guard !body.contains("/") && !body.contains("*") && !body.contains("$") else { return nil }
            return normalize(body)
        }
        return normalize(String(fields[1]))
    }

    static func normalize(_ raw: String) -> String? {
        var host = raw.trimmingCharacters(in: .whitespaces).lowercased()
        if host.hasPrefix(".") { host.removeFirst() }
        if host.hasSuffix(".") { host.removeLast() }
        guard !host.isEmpty, host.contains("."), !host.contains("/"), !host.contains(" ") else { return nil }
        guard host.unicodeScalars.allSatisfy({ CharacterSet.alphanumerics.union(CharacterSet(charactersIn: ".-_")).contains($0) }) else { return nil }
        if host == "localhost" || isIPAddress(host) { return nil }
        return host
    }

    static func isIPAddress(_ host: String) -> Bool {
        if host.contains(":") { return true }
        let parts = host.split(separator: ".")
        return parts.count == 4 && parts.allSatisfy { UInt8($0) != nil }
    }
}

/// Domain matcher with optional subdomain matching.
struct DomainMatcher {
    private(set) var domains: Set<String>

    init(_ domains: Set<String> = []) {
        self.domains = domains
    }

    mutating func formUnion(_ other: Set<String>) {
        domains.formUnion(other)
    }

    var isEmpty: Bool { domains.isEmpty }

    func matches(_ host: String) -> Bool {
        guard !domains.isEmpty else { return false }
        var candidate = host.lowercased()
        if candidate.hasSuffix(".") { candidate.removeLast() }
        if domains.contains(candidate) { return true }
        var remainder = candidate
        while let dot = remainder.firstIndex(of: ".") {
            remainder = String(remainder[remainder.index(after: dot)...])
            if domains.contains(remainder) { return true }
        }
        return false
    }

    func matches(url: URL) -> Bool {
        guard let host = url.host else { return false }
        return matches(host)
    }
}

/// Small starter list. A larger list can be dropped into prisma/blocklist
/// as blocklist.txt and is merged at runtime.
enum BundledBlocklist {
    static let domains: Set<String> = [
        "doubleclick.net", "googlesyndication.com", "googleadservices.com",
        "adservice.google.com", "ads.yahoo.com", "adnxs.com", "rubiconproject.com",
        "pubmatic.com", "openx.net", "criteo.com", "criteo.net", "taboola.com",
        "outbrain.com", "media.net", "amazon-adsystem.com", "scorecardresearch.com",
        "quantserve.com", "moatads.com", "adcolony.com", "applovin.com",
        "unityads.unity3d.com", "mopub.com", "inmobi.com", "chartboost.com",
        "vungle.com", "ironsrc.com", "analytics.twitter.com",
        "google-analytics.com", "googletagmanager.com", "hotjar.com",
        "mixpanel.com", "segment.io", "branch.io", "adjust.com", "appsflyer.com",
        "kochava.com", "onesignal.com", "flurry.com", "newrelic.com",
        "bugsnag.com", "crashlytics.com", "sentry-cdn.com",
        "tracking.example", "telemetry.mozilla.org",
        "ad.doubleclick.net", "pagead2.googlesyndication.com",
        "tpc.googlesyndication.com", "securepubads.g.doubleclick.net",
        "static.doubleclick.net", "adserver.juicyads.com", "exoclick.com",
        "juicyads.com", "trafficjunky.net", "propellerads.com", "popads.net",
        "onclickads.net", "zedo.com", "adform.net", "smartadserver.com",
        "casalemedia.com", "contextweb.com", "indexww.com", "sharethrough.com",
        "teads.tv", "spotxchange.com", "springserve.com", "yieldmo.com",
        "3lift.com", "bidswitch.net", "sovrn.com", "gumgum.com",
        "mgid.com", "revcontent.com", "adroll.com",
        "mathtag.com", "tidaltv.com", "turn.com", "tapad.com",
        "bluekai.com", "krxd.net", "demdex.net", "omtrdc.net",
        "everesttech.net", "agkn.com", "rlcdn.com", "exelator.com"
    ]
}
