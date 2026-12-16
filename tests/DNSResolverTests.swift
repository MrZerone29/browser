import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import Prisma

final class DNSResolverTests: XCTestCase {
    private let address = "93.184.216.34"

    /// Builds a fake DoH endpoint backed by URLProtocol that answers
    /// example.com with 93.184.216.34 and counts how often it is asked.
    private final class FakeDoH: URLProtocol {
        static var requestCount = 0
        static var responseAddress: [UInt8] = [93, 184, 216, 34]

        override class func canInit(with request: URLRequest) -> Bool { true }
        override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

        override func startLoading() {
            FakeDoH.requestCount += 1
            var body: [UInt8] = []
            if let data = request.httpBody ?? request.httpBodyStream.flatMap(Self.read) {
                body = [UInt8](data)
            }
            let questionEnd = min(body.count, 12 + 13 + 4)
            var header = Array(body.prefix(12))
            header[2] = 0x81
            header[3] = 0x80
            header[6] = 0; header[7] = 1
            header[8] = 0; header[9] = 0
            header[10] = 0; header[11] = 0
            var reply = Data(header)
            reply.append(contentsOf: body[12..<questionEnd])
            reply.append(contentsOf: [0xc0, 0x0c, 0x00, 0x01, 0x00, 0x01, 0x00, 0x00, 0x00, 0x3c, 0x00, 0x04])
            reply.append(contentsOf: FakeDoH.responseAddress)

            let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: "HTTP/1.1",
                                           headerFields: ["Content-Type": "application/dns-message"])!
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: reply)
            client?.urlProtocolDidFinishLoading(self)
        }

        override func stopLoading() {}

        private static func read(_ stream: InputStream) -> Data? {
            stream.open()
            defer { stream.close() }
            var data = Data()
            var buffer = [UInt8](repeating: 0, count: 1024)
            while stream.hasBytesAvailable {
                let count = stream.read(&buffer, maxLength: buffer.count)
                if count <= 0 { break }
                data.append(buffer, count: count)
            }
            return data
        }
    }

    private var session: URLSession!

    override func setUp() {
        super.setUp()
        FakeDoH.requestCount = 0
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [FakeDoH.self]
        session = URLSession(configuration: configuration)
    }

    private func resolver(matcher: DomainMatcher = DomainMatcher()) -> DNSResolver {
        DNSResolver(servers: ["https://doh.test/dns-query"], matcher: matcher, session: session)
    }

    func testResolveAndCache() {
        let resolver = self.resolver()
        let first = expectation(description: "first")
        var firstAddresses: [String] = []
        resolver.resolve(host: "example.com") { result in
            if case .success(let response) = result { firstAddresses = response.addresses }
            first.fulfill()
        }
        wait(for: [first], timeout: 5)
        XCTAssertEqual(firstAddresses, [address])

        let second = expectation(description: "second")
        resolver.resolve(host: "example.com") { _ in second.fulfill() }
        wait(for: [second], timeout: 5)

        XCTAssertEqual(FakeDoH.requestCount, 1, "second lookup must come from cache")
        XCTAssertEqual(resolver.statistics.cached, 1)
    }

    func testCacheIsPerRecordType() {
        let resolver = self.resolver()
        for (host, type) in [("example.com", DNSRecordType.a), ("example.com", DNSRecordType.aaaa)] {
            let done = expectation(description: "\(type)")
            resolver.resolve(host: host, type: type) { _ in done.fulfill() }
            wait(for: [done], timeout: 5)
        }
        XCTAssertEqual(FakeDoH.requestCount, 2)
    }

    func testRawQueryIsBlockedForListedHost() throws {
        let resolver = self.resolver(matcher: DomainMatcher(["ads.example.com"]))
        let query = DNSCodec.encodeQuery(DNSQuestion(name: "ads.example.com"), id: 7)
        let reply = try XCTUnwrap(resolver.handleRawQuery(query))
        let decoded = try DNSCodec.decodeResponse(reply)
        XCTAssertEqual(decoded.id, 7)
        XCTAssertTrue(decoded.answers.isEmpty)
        XCTAssertEqual(resolver.statistics.blocked, 1)
        XCTAssertEqual(FakeDoH.requestCount, 0, "blocked hosts must not be resolved")
    }

    func testRawQueryRelaysAndSynthesisesPTR() throws {
        let resolver = self.resolver()
        let aQuery = DNSCodec.encodeQuery(DNSQuestion(name: "example.com"), id: 9)
        let aReply = try XCTUnwrap(resolver.handleRawQuery(aQuery))
        XCTAssertEqual(try DNSCodec.decodeResponse(aReply).addresses, [address])

        let ptrQuery = DNSCodec.encodeQuery(DNSQuestion(name: "34.216.184.93.in-addr.arpa", type: DNSRecordType.ptr), id: 10)
        let ptrReply = try XCTUnwrap(resolver.handleRawQuery(ptrQuery))
        let decoded = try DNSCodec.decodeResponse(ptrReply)
        XCTAssertEqual(decoded.answers.count, 1)
        XCTAssertEqual(decoded.answers[0].type, DNSRecordType.ptr)
        XCTAssertEqual(String(data: decoded.answers[0].data, encoding: .utf8), "example.com",
                       "PTR rdata is decoded from wire format to a hostname")
    }

    func testMalformedQueryReturnsNil() {
        XCTAssertNil(resolver().handleRawQuery(Data()))
        XCTAssertNil(resolver().handleRawQuery(Data(repeating: 0xff, count: 8)))
    }
}
