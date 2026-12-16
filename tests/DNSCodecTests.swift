import XCTest
@testable import Prisma

final class DNSCodecTests: XCTestCase {
    func testEncodeQueryRoundTrip() throws {
        let question = DNSQuestion(name: "example.com", type: DNSRecordType.a)
        let query = DNSCodec.encodeQuery(question, id: 0x1234)
        XCTAssertEqual(query.count, 12 + 13 + 4)
        XCTAssertEqual([UInt8](query.prefix(2)), [0x12, 0x34])
        XCTAssertEqual(query[4], 0)
        XCTAssertEqual(query[5], 1)
    }

    func testDecodeCompressedResponse() throws {
        // Header + question + answer with a compression pointer to the question name.
        var bytes: [UInt8] = [
            0x12, 0x34, 0x81, 0x80, 0x00, 0x01, 0x00, 0x01, 0x00, 0x00, 0x00, 0x00
        ]
        bytes += [7] + Array("example".utf8) + [3] + Array("com".utf8) + [0]
        bytes += [0x00, 0x01, 0x00, 0x01]
        bytes += [0xc0, 0x0c, 0x00, 0x01, 0x00, 0x01, 0x00, 0x00, 0x00, 0x3c, 0x00, 0x04, 93, 184, 216, 34]

        let response = try DNSCodec.decodeResponse(Data(bytes))
        XCTAssertEqual(response.id, 0x1234)
        XCTAssertEqual(response.responseCode, .noError)
        XCTAssertEqual(response.answers.count, 1)
        XCTAssertEqual(response.answers[0].name, "example.com")
        XCTAssertEqual(response.addresses, ["93.184.216.34"])
    }

    func testNXDomainCode() throws {
        var bytes: [UInt8] = [0, 1, 0x81, 0x83, 0, 1, 0, 0, 0, 0, 0, 0]
        bytes += [7] + Array("missing".utf8) + [3] + Array("com".utf8) + [0]
        bytes += [0x00, 0x01, 0x00, 0x01]
        let response = try DNSCodec.decodeResponse(Data(bytes))
        XCTAssertEqual(response.responseCode, .nameError)
        XCTAssertTrue(response.answers.isEmpty)
    }

    func testAAAAAddressFormatting() throws {
        var bytes: [UInt8] = [0, 2, 0x81, 0x80, 0, 1, 0, 1, 0, 0, 0, 0]
        bytes += [3] + Array("abc".utf8) + [0]
        bytes += [0x00, 0x1c, 0x00, 0x01]
        bytes += [0xc0, 0x0c, 0x00, 0x1c, 0x00, 0x01, 0x00, 0x00, 0x00, 0x3c, 0x00, 0x10]
        bytes += [0x20, 0x01, 0x0d, 0xb8, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1]
        let response = try DNSCodec.decodeResponse(Data(bytes))
        XCTAssertEqual(response.addresses, ["2001:db8:0:0:0:0:0:1"])
    }

    func testTruncatedDataThrows() {
        XCTAssertThrowsError(try DNSCodec.decodeResponse(Data([0, 1])))
        XCTAssertThrowsError(try DNSCodec.decodeResponse(Data([0, 1, 0x81, 0x80, 0, 1, 0, 1, 0, 0, 0, 0])))
    }

    func testBlockedResponseEchoesQuestion() throws {
        let question = DNSQuestion(name: "ads.example.com", type: DNSRecordType.a)
        let query = DNSCodec.encodeQuery(question, id: 0xbeef)
        let reply = DNSCodec.encodeBlockedResponse(for: query)

        XCTAssertEqual([UInt8](reply.prefix(2)), [0xbe, 0xef])
        XCTAssertEqual(reply[2] & 0x80, 0x80, "QR bit must be set")
        XCTAssertEqual(reply[6], 0)
        XCTAssertEqual(reply[7], 0)

        let decoded = try DNSCodec.decodeResponse(reply)
        XCTAssertEqual(decoded.responseCode, .noError)
        XCTAssertTrue(decoded.answers.isEmpty)
    }

    func testPointerLoopIsRejected() {
        var bytes: [UInt8] = [0, 1, 0x81, 0x80, 0, 1, 0, 0, 0, 0, 0, 0]
        bytes += [0xc0, 0x0c, 0x00, 0x01, 0x00, 0x01]
        XCTAssertThrowsError(try DNSCodec.decodeResponse(Data(bytes)))
    }
}
