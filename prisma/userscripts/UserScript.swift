import Foundation

/// A minimal, dependency-free JSON model so userscripts can be stored as text.
enum JSONValue: Equatable {
    case null
    case bool(Bool)
    case number(Double)
    case string(String)
    case array([JSONValue])
    case object([String: JSONValue])

    var stringValue: String? {
        if case .string(let value) = self { return value }
        return nil
    }

    var boolValue: Bool? {
        if case .bool(let value) = self { return value }
        return nil
    }

    var arrayValue: [JSONValue]? {
        if case .array(let value) = self { return value }
        return nil
    }

    var objectValue: [String: JSONValue]? {
        if case .object(let value) = self { return value }
        return nil
    }

    subscript(key: String) -> JSONValue? { objectValue?[key] }

    static func parse(_ text: String) -> JSONValue? {
        guard let data = text.data(using: .utf8) else { return nil }
        return try? JSONDecoder().decode(JSONValue.self, from: data)
    }

    var stringList: [String] {
        switch self {
        case .string(let value): return [value]
        case .array(let values): return values.compactMap { $0.stringValue }
        default: return []
        }
    }
}

extension JSONValue: Codable {
    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() { self = .null }
        else if let value = try? container.decode(Bool.self) { self = .bool(value) }
        else if let value = try? container.decode(Double.self) { self = .number(value) }
        else if let value = try? container.decode(String.self) { self = .string(value) }
        else if let value = try? container.decode([JSONValue].self) { self = .array(value) }
        else if let value = try? container.decode([String: JSONValue].self) { self = .object(value) }
        else { throw DecodingError.dataCorruptedError(in: container, debugDescription: "Unsupported JSON value") }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .null: try container.encodeNil()
        case .bool(let value): try container.encode(value)
        case .number(let value): try container.encode(value)
        case .string(let value): try container.encode(value)
        case .array(let value): try container.encode(value)
        case .object(let value): try container.encode(value)
        }
    }
}

struct UserScript: Identifiable, Equatable, Codable {
    var id = UUID()
    var name: String
    var source: String
    var enabled: Bool = true
    var runAtDocumentStart: Bool = false

    /// Hostnames this script applies to. Empty means every site.
    var matchPatterns: [String] = []
    var excludePatterns: [String] = []

    var metadata: [String: JSONValue] {
        UserScriptParser.metadata(in: source)
    }

    func applies(to url: URL) -> Bool {
        guard let host = url.host?.lowercased() else { return matchPatterns.isEmpty }
        if excludePatterns.contains(where: { UserScript.match(pattern: $0, host: host, url: url) }) { return false }
        if matchPatterns.isEmpty { return true }
        return matchPatterns.contains { UserScript.match(pattern: $0, host: host, url: url) }
    }

    static func match(pattern: String, host: String, url: URL) -> Bool {
        var rest = pattern.trimmingCharacters(in: .whitespaces)
        guard !rest.isEmpty else { return false }
        if rest == "*" { return true }
        if let schemeEnd = rest.range(of: "://") {
            rest = String(rest[schemeEnd.upperBound...])
        }
        var hostPattern = rest
        var pathPattern = ""
        if let slash = rest.firstIndex(of: "/") {
            hostPattern = String(rest[..<slash])
            pathPattern = String(rest[slash...])
        }
        guard glob(match: hostPattern, in: host) else { return false }
        let path = pathPattern.drop(while: { $0 == "/" })
        guard !path.isEmpty, path != "*" else { return true }
        let full = (url.path + (url.query.map { "?" + $0 } ?? "")).drop(while: { $0 == "/" })
        return glob(match: String(path), in: String(full))
    }

    /// Supports `*` wildcards, e.g. "*.example.com".
    static func glob(match pattern: String, in text: String) -> Bool {
        let p = pattern.lowercased()
        let t = text.lowercased()
        if !p.contains("*") { return p == t }
        let parts = p.split(separator: "*", omittingEmptySubsequences: false).map(String.init)
        if p.hasPrefix("*") && p.hasSuffix("*") {
            return parts.allSatisfy { $0.isEmpty || t.contains($0) }
        }
        if p.hasPrefix("*") {
            guard let last = parts.last else { return true }
            return t.hasSuffix(last)
        }
        if p.hasSuffix("*") {
            guard let first = parts.first else { return true }
            return t.hasPrefix(first)
        }
        var cursor = t.startIndex
        for (index, part) in parts.enumerated() {
            guard let range = t.range(of: part, range: cursor..<t.endIndex) else { return false }
            if index == 0 && range.lowerBound != t.startIndex { return false }
            cursor = range.upperBound
        }
        return parts.last?.isEmpty == true || cursor == t.endIndex
    }
}

enum UserScriptParser {
    /// Reads `// @key value` metadata lines from the userscript header.
    static func metadata(in source: String) -> [String: JSONValue] {
        var result: [String: JSONValue] = [:]
        for line in source.split(separator: "\n", omittingEmptySubsequences: false) {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty { continue }
            // The metadata block is the leading run of comment lines.
            guard trimmed.hasPrefix("//") else { break }
            guard let at = trimmed.firstIndex(of: "@") else { continue }
            let rest = trimmed[trimmed.index(after: at)...].trimmingCharacters(in: .whitespaces)
            let key = rest.split(separator: " ", maxSplits: 1).first.map(String.init) ?? ""
            let value = rest.split(separator: " ", maxSplits: 1).dropFirst().first.map(String.init)?
                .trimmingCharacters(in: .whitespaces) ?? ""
            guard !key.isEmpty else { continue }
            if key.hasPrefix("match") || key.hasPrefix("include") || key.hasPrefix("exclude") || key.hasPrefix("connect") {
                var list = result[key]?.arrayValue ?? []
                list.append(.string(value))
                result[key] = .array(list)
            } else if result[key] == nil {
                result[key] = .string(value)
            }
        }
        return result
    }

    static func script(named name: String, source: String) -> UserScript {
        let meta = metadata(in: source)
        var script = UserScript(name: meta["name"]?.stringValue ?? name, source: source)
        script.matchPatterns = meta["match"]?.stringList ?? meta["include"]?.stringList ?? []
        script.excludePatterns = meta["exclude"]?.stringList ?? []
        let runAt = meta["run-at"]?.stringValue ?? ""
        script.runAtDocumentStart = runAt.contains("document-start")
        return script
    }

    /// Wraps several scripts into one IIFE with a shared GM API surface.
    static func compose(_ scripts: [UserScript], documentStart: Bool, gmStoreJSON: String = "{}") -> String {
        let selected = scripts.filter { $0.enabled && $0.runAtDocumentStart == documentStart }
        guard !selected.isEmpty else { return "" }
        var output = "(function(){\n'use strict';\n"
        output += GMAPI.source(storeJSON: gmStoreJSON)
        for script in selected {
            output += "\n;(function(){ /* \(escapeComment(script.name)) */\n"
            output += script.source
            output += "\n})();\n"
        }
        output += "})();\n"
        return output
    }

    static func escapeComment(_ text: String) -> String {
        text.replacingOccurrences(of: "*/", with: "* /").replacingOccurrences(of: "\n", with: " ")
    }
}

/// Minimal Tampermonkey-compatible API backed by native storage.
enum GMAPI {
    static func source(storeJSON: String) -> String {
        let safeStore = storeJSON.isEmpty ? "{}" : storeJSON
        return """
    var GM_info = { scriptHandler: 'Prisma', version: '1.0' };
    var GM = {
      _store: (window.__prismaGMStore = \(safeStore)),
      getValue: function(k, d){ var v = this._store[k]; return v === undefined ? d : v; },
      setValue: function(k, v){ this._store[k] = v; try { window.webkit.messageHandlers.prismaGM.postMessage({op:'set', key:k, value:JSON.stringify(v)}); } catch(e){} },
      deleteValue: function(k){ delete this._store[k]; try { window.webkit.messageHandlers.prismaGM.postMessage({op:'del', key:k}); } catch(e){} },
      listValues: function(){ return Object.keys(this._store); },
      addStyle: function(css){ var s = document.createElement('style'); s.textContent = css; (document.head || document.documentElement).appendChild(s); return s; },
      xmlHttpRequest: function(){ return new XMLHttpRequest(); },
      openInTab: function(url){ try { window.webkit.messageHandlers.prismaOpenTab.postMessage(String(url)); } catch(e){} },
      notification: function(text){ console.log('[GM]', text); },
      log: function(){ console.log.apply(console, arguments); }
    };
    var unsafeWindow = window;
    function GM_getValue(k, d){ return GM.getValue(k, d); }
    function GM_setValue(k, v){ return GM.setValue(k, v); }
    function GM_deleteValue(k){ return GM.deleteValue(k); }
    function GM_listValues(){ return GM.listValues(); }
    function GM_addStyle(css){ return GM.addStyle(css); }
    function GM_xmlhttpRequest(details){ var xhr = new XMLHttpRequest(); xhr.open(details.method || 'GET', details.url, true); if (details.headers) { for (var h in details.headers) { try { xhr.setRequestHeader(h, details.headers[h]); } catch(e){} } } xhr.onload = function(){ if (details.onload) details.onload({ responseText: xhr.responseText, status: xhr.status, responseHeaders: xhr.getAllResponseHeaders() }); }; xhr.onerror = function(){ if (details.onerror) details.onerror(xhr); }; xhr.send(details.data || null); return xhr; }
    function GM_openInTab(url){ return GM.openInTab(url); }
    function GM_log(){ return GM.log.apply(GM, arguments); }
    """
    }
}
