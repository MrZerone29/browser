import Foundation

enum DNSResponseCode: Int, Equatable {
    case noError = 0
    case formatError = 1
    case serverFailure = 2
    case nameError = 3
    case notImplemented = 4
    case refused = 5
}

struct DNSQuestion: Equatable {
    let name: String
    let type: UInt16
    let dnsClass: UInt16

    init(name: String, type: UInt16 = 1, dnsClass: UInt16 = 1) {
        self.name = name
        self.type = type
        self.dnsClass = dnsClass
    }
}

enum DNSRecordType {
    static let a: UInt16 = 1
    static let cname: UInt16 = 5
    static let ptr: UInt16 = 12
    static let aaaa: UInt16 = 28
    static let https: UInt16 = 65
}

struct DNSAnswer: Equatable {
    let name: String
    let type: UInt16
    let ttl: UInt32
    let data: Data
}

struct DNSResponse: Equatable {
    let id: UInt16
    let responseCode: DNSResponseCode
    let answers: [DNSAnswer]
    let flags: UInt16

    var addresses: [String] {
        answers.compactMap { answer in
            switch answer.type {
            case DNSRecordType.a where answer.data.count == 4:
                return answer.data.map { String($0) }.joined(separator: ".")
            case DNSRecordType.aaaa where answer.data.count == 16:
                var groups: [String] = []
                var iterator = answer.data.makeIterator()
                while let high = iterator.next(), let low = iterator.next() {
                    groups.append(String(format: "%x", (UInt16(high) << 8) | UInt16(low)))
                }
                return groups.joined(separator: ":")
            default:
                return nil
            }
        }
    }
}

enum DNSCodec {
    struct Error: Swift.Error, Equatable {
        let reason: String
    }

    static func encodeQuery(_ question: DNSQuestion, id: UInt16, recursionDesired: Bool = true) -> Data {
        var data = Data()
        data.append(UInt8(id >> 8))
        data.append(UInt8(id & 0xff))
        let flags: UInt16 = recursionDesired ? 0x0100 : 0
        data.append(UInt8(flags >> 8))
        data.append(UInt8(flags & 0xff))
        data.append(contentsOf: [0, 1, 0, 0, 0, 0, 0, 0])
        for label in question.name.split(separator: ".") {
            let bytes = Array(label.utf8)
            guard bytes.count <= 63 else { continue }
            data.append(UInt8(bytes.count))
            data.append(contentsOf: bytes)
        }
        data.append(0)
        data.append(UInt8(question.type >> 8))
        data.append(UInt8(question.type & 0xff))
        data.append(UInt8(question.dnsClass >> 8))
        data.append(UInt8(question.dnsClass & 0xff))
        return data
    }

    static func decodeResponse(_ data: Data) throws -> DNSResponse {
        let bytes = [UInt8](data)
        guard bytes.count >= 12 else { throw Error(reason: "header too short") }
        let id = UInt16(bytes[0]) << 8 | UInt16(bytes[1])
        let flags = UInt16(bytes[2]) << 8 | UInt16(bytes[3])
        let code = DNSResponseCode(rawValue: Int(flags & 0x000f)) ?? .serverFailure
        let qdCount = Int(bytes[4]) << 8 | Int(bytes[5])
        let anCount = Int(bytes[6]) << 8 | Int(bytes[7])
        var offset = 12

        for _ in 0..<qdCount {
            _ = try readName(bytes, offset: &offset)
            guard offset + 4 <= bytes.count else { throw Error(reason: "question truncated") }
            offset += 4
        }

        var answers: [DNSAnswer] = []
        for _ in 0..<anCount {
            let name = try readName(bytes, offset: &offset)
            guard offset + 10 <= bytes.count else { throw Error(reason: "answer truncated") }
            let type = UInt16(bytes[offset]) << 8 | UInt16(bytes[offset + 1])
            let ttl = UInt32(bytes[offset + 4]) << 24 | UInt32(bytes[offset + 5]) << 16
                | UInt32(bytes[offset + 6]) << 8 | UInt32(bytes[offset + 7])
            let length = Int(bytes[offset + 8]) << 8 | Int(bytes[offset + 9])
            offset += 10
            guard offset + length <= bytes.count else { throw Error(reason: "rdata truncated") }
            let rdata = try decodeRData(bytes, offset: offset, length: length, type: type)
            offset += length
            answers.append(DNSAnswer(name: name, type: type, ttl: ttl, data: rdata))
        }
        return DNSResponse(id: id, responseCode: code, answers: answers, flags: flags)
    }

    /// Name-typed rdata (CNAME, PTR, NS, DNAME) may use compression, so the
    /// name is resolved to plain text instead of being kept as raw bytes.
    private static func decodeRData(_ bytes: [UInt8], offset: Int, length: Int, type: UInt16) throws -> Data {
        if [2, 5, 12, 39].contains(type) {
            var cursor = offset
            let name = try readName(bytes, offset: &cursor)
            return Data(name.utf8)
        }
        return Data(bytes[offset..<(offset + length)])
    }

    static func readName(_ bytes: [UInt8], offset: inout Int) throws -> String {
        var labels: [String] = []
        var cursor = offset
        var jumped = false
        var jumps = 0
        while cursor < bytes.count {
            let length = Int(bytes[cursor])
            if length == 0 {
                cursor += 1
                break
            }
            if length & 0xc0 == 0xc0 {
                guard cursor + 1 < bytes.count else { throw Error(reason: "bad pointer") }
                let pointer = (length & 0x3f) << 8 | Int(bytes[cursor + 1])
                if !jumped { offset = cursor + 2 }
                jumped = true
                jumps += 1
                guard jumps < 16 else { throw Error(reason: "pointer loop") }
                cursor = pointer
                continue
            }
            guard cursor + 1 + length <= bytes.count else { throw Error(reason: "label truncated") }
            let labelBytes = bytes[(cursor + 1)..<(cursor + 1 + length)]
            labels.append(String(decoding: labelBytes, as: UTF8.self))
            cursor += 1 + length
        }
        if !jumped { offset = cursor }
        return labels.joined(separator: ".")
    }

    /// Builds a NOERROR/NODATA reply that echoes the question, used to sink
    /// blocked domains without breaking TLS.
    static func encodeBlockedResponse(for query: Data) -> Data {
        guard query.count >= 12 else { return Data() }
        var header = Array(query.prefix(12))
        header[2] = header[2] | 0x80
        header[3] = (header[3] & 0xf0) | UInt8(DNSResponseCode.noError.rawValue)
        for index in 6...11 { header[index] = 0 }
        let bytes = [UInt8](query)
        var cursor = 12
        let qdCount = Int(bytes[4]) << 8 | Int(bytes[5])
        for _ in 0..<qdCount {
            guard (try? readName(bytes, offset: &cursor)) != nil else { break }
            cursor += 4
        }
        let questionEnd = min(cursor, query.count)
        var response = Data(header)
        response.append(query.subdata(in: 12..<questionEnd))
        return response
    }
}
