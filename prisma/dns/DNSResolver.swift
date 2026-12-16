import Foundation

struct DNSStatistics: Equatable {
    var allowed: Int = 0
    var blocked: Int = 0
    var cached: Int = 0
    var failed: Int = 0
}

/// DNS-over-HTTPS resolver with an in-memory TTL cache, an optional domain
/// blocklist, and PTR synthesis for hosts resolved through it. Used both by the
/// browser (address lookup) and by the DNS proxy extension (raw query relay).
final class DNSResolver {
    static let defaultServer = "https://cloudflare-dns.com/dns-query"

    struct CacheKey: Hashable {
        let host: String
        let type: UInt16
    }

    private struct CacheEntry {
        let response: DNSResponse
        let expires: Date
    }

    private let servers: [String]
    private let matcher: DomainMatcher
    private let session: URLSession
    private let lock = NSLock()
    private var cache: [CacheKey: CacheEntry] = [:]
    private var reverseMap: [String: String] = [:]
    private var stats = DNSStatistics()

    init(servers: [String], matcher: DomainMatcher = DomainMatcher(), session: URLSession? = nil) {
        self.servers = servers
        self.matcher = matcher
        if let session = session {
            self.session = session
        } else {
            let config = URLSessionConfiguration.ephemeral
            config.timeoutIntervalForRequest = 6
            config.timeoutIntervalForResource = 8
            config.httpMaximumConnectionsPerHost = 4
            config.httpShouldUsePipelining = true
            config.requestCachePolicy = .reloadIgnoringLocalCacheData
            self.session = URLSession(configuration: config)
        }
    }

    var statistics: DNSStatistics {
        lock.lock(); defer { lock.unlock() }
        return stats
    }

    func isBlocked(_ host: String) -> Bool {
        matcher.matches(host)
    }

    /// Resolves a hostname through DoH, using the cache when a fresh entry exists.
    func resolve(host: String, type: UInt16 = DNSRecordType.a,
                 completion: @escaping (Result<DNSResponse, Swift.Error>) -> Void) {
        let normalized = host.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: "."))
        guard !normalized.isEmpty else {
            completion(.failure(DNSCodec.Error(reason: "empty host")))
            return
        }
        let key = CacheKey(host: normalized, type: type)
        lock.lock()
        if let entry = cache[key], entry.expires > Date() {
            stats.cached += 1
            stats.allowed += 1
            lock.unlock()
            completion(.success(entry.response))
            return
        }
        lock.unlock()

        let query = DNSCodec.encodeQuery(DNSQuestion(name: normalized, type: type), id: UInt16.random(in: 1...UInt16.max))
        send(query) { [weak self] result in
            guard let self = self else { return }
            switch result {
            case .success(let data):
                do {
                    let response = try DNSCodec.decodeResponse(data)
                    self.store(response, for: key)
                    completion(.success(response))
                } catch {
                    self.record(failure: true)
                    completion(.failure(error))
                }
            case .failure(let error):
                self.record(failure: true)
                completion(.failure(error))
            }
        }
    }

    /// Synchronous bridge for the extension's delegate callback.
    func resolveSynchronously(host: String, type: UInt16, timeout: TimeInterval = 7) -> DNSResponse? {
        let semaphore = DispatchSemaphore(value: 0)
        var output: DNSResponse?
        resolve(host: host, type: type) { result in
            if case .success(let response) = result { output = response }
            semaphore.signal()
        }
        _ = semaphore.wait(timeout: .now() + timeout)
        return output
    }

    /// Handles a raw DNS query packet coming from the network extension.
    /// Returns the response packet, or nil if nothing could be produced.
    func handleRawQuery(_ query: Data) -> Data? {
        let bytes = [UInt8](query)
        var offset = 12
        guard bytes.count > 12, let name = try? DNSCodec.readName(bytes, offset: &offset), offset + 4 <= bytes.count else {
            return nil
        }
        let qType = UInt16(bytes[offset]) << 8 | UInt16(bytes[offset + 1])

        if matcher.matches(name) {
            record(blocked: true)
            return DNSCodec.encodeBlockedResponse(for: query)
        }

        if qType == DNSRecordType.ptr, let host = reverseLookup(name) {
            return ptrResponse(for: query, host: host, name: name)
        }

        let semaphore = DispatchSemaphore(value: 0)
        var output: Data?
        send(query) { result in
            if case .success(let data) = result { output = data }
            semaphore.signal()
        }
        _ = semaphore.wait(timeout: .now() + 7)
        if output != nil {
            if qType == DNSRecordType.a || qType == DNSRecordType.aaaa,
               let data = output, let response = try? DNSCodec.decodeResponse(data) {
                rememberReverse(name: name, addresses: response.addresses)
            }
            record(blocked: false)
        } else {
            record(failure: true)
        }
        return output
    }

    // MARK: - Transport

    private func send(_ query: Data, completion: @escaping (Result<Data, Swift.Error>) -> Void) {
        guard !servers.isEmpty else {
            completion(.failure(DNSCodec.Error(reason: "no DNS server configured")))
            return
        }
        attempt(serverIndex: 0, query: query, lastError: nil, completion: completion)
    }

    private func attempt(serverIndex: Int, query: Data, lastError: Swift.Error?,
                         completion: @escaping (Result<Data, Swift.Error>) -> Void) {
        guard serverIndex < servers.count, let url = URL(string: servers[serverIndex]) else {
            completion(.failure(lastError ?? DNSCodec.Error(reason: "all DNS servers failed")))
            return
        }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/dns-message", forHTTPHeaderField: "Content-Type")
        request.setValue("application/dns-message", forHTTPHeaderField: "Accept")
        request.httpBody = query

        let task = session.dataTask(with: request) { [weak self] data, response, error in
            guard let self = self else { return }
            if let error = error {
                self.attempt(serverIndex: serverIndex + 1, query: query, lastError: error, completion: completion)
                return
            }
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            if let data = data, status == 200, data.count >= 12 {
                completion(.success(data))
            } else {
                self.attempt(serverIndex: serverIndex + 1, query: query,
                             lastError: DNSCodec.Error(reason: "bad DoH response (\(status))"), completion: completion)
            }
        }
        task.resume()
    }

    // MARK: - Cache and bookkeeping

    private func store(_ response: DNSResponse, for key: CacheKey) {
        let ttl = response.answers.map { $0.ttl }.min() ?? 60
        let lifetime = TimeInterval(max(15, min(ttl, 3600)))
        lock.lock()
        cache[key] = CacheEntry(response: response, expires: Date().addingTimeInterval(lifetime))
        if cache.count > 512 {
            let now = Date()
            cache = cache.filter { $0.value.expires > now }
            if cache.count > 512 { cache.removeAll() }
        }
        stats.allowed += 1
        lock.unlock()
        rememberReverse(name: key.host, addresses: response.addresses)
    }

    private func rememberReverse(name: String, addresses: [String]) {
        guard !addresses.isEmpty else { return }
        lock.lock()
        for address in addresses where reverseMap.count < 1024 {
            reverseMap[reverseName(for: address)] = name
        }
        lock.unlock()
    }

    private func reverseLookup(_ queryName: String) -> String? {
        let key = queryName.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: "."))
        lock.lock(); defer { lock.unlock() }
        return reverseMap[key]
    }

    private func reverseName(for address: String) -> String {
        if address.contains(":") {
            // ip6.arpa needs all 32 nibbles, so each group is zero-padded to 4.
            let hex = address.split(separator: ":")
                .map { String(repeating: "0", count: max(0, 4 - $0.count)) + $0 }
                .joined()
            return hex.reversed().map { String($0) }.joined(separator: ".") + ".ip6.arpa"
        }
        return address.split(separator: ".").reversed().joined(separator: ".") + ".in-addr.arpa"
    }

    private func ptrResponse(for query: Data, host: String, name: String) -> Data? {
        let bytes = [UInt8](query)
        var offset = 12
        guard (try? DNSCodec.readName(bytes, offset: &offset)) != nil else { return nil }
        offset += 4
        var header = Array(query.prefix(12))
        header[2] = header[2] | 0x80
        header[3] = (header[3] & 0xf0) | UInt8(DNSResponseCode.noError.rawValue)
        header[6] = 0; header[7] = 1
        header[8] = 0; header[9] = 0
        header[10] = 0; header[11] = 0
        var response = Data(header)
        response.append(query.subdata(in: 12..<offset))
        response.append(contentsOf: [0xc0, 0x0c])
        response.append(contentsOf: [0x00, 0x0c, 0x00, 0x01])
        response.append(contentsOf: [0x00, 0x00, 0x00, 0x3c])
        let encoded = encodeName(host)
        response.append(UInt8(encoded.count >> 8))
        response.append(UInt8(encoded.count & 0xff))
        response.append(encoded)
        return response
    }

    private func encodeName(_ name: String) -> Data {
        var data = Data()
        for label in name.split(separator: ".") {
            let bytes = Array(label.utf8)
            data.append(UInt8(bytes.count))
            data.append(contentsOf: bytes)
        }
        data.append(0)
        return data
    }

    private func record(blocked: Bool) {
        lock.lock()
        if blocked { stats.blocked += 1 } else { stats.allowed += 1 }
        lock.unlock()
    }

    private func record(failure: Bool) {
        lock.lock()
        stats.failed += 1
        lock.unlock()
    }
}
