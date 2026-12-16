import Foundation

/// Merges the starter list with an optional bundled blocklist.txt so the list
/// can be grown without touching Swift code.
enum BlocklistSource {
    static func matcher(bundle: Bundle = .main) -> DomainMatcher {
        var matcher = DomainMatcher(BundledBlocklist.domains)
        if let url = bundle.url(forResource: "blocklist", withExtension: "txt"),
           let text = try? String(contentsOf: url, encoding: .utf8) {
            matcher.formUnion(BlocklistParser.parse(text))
        }
        return matcher
    }
}
