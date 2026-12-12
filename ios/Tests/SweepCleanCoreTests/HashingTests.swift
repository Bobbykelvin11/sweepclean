import XCTest
@testable import SweepCleanCore

final class HashingTests: XCTestCase {
    func testKnownVectors() {
        XCTAssertEqual(SHA256Hasher.hex(of: Data("abc".utf8)), "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad")
        XCTAssertEqual(SHA256Hasher.hex(of: Data()), "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855")
    }

    func testPortableMatchesAcrossChunking() {
        let data = Data((0..<10_000).map { UInt8(truncatingIfNeeded: $0 &* 31 &+ 7) })
        var one = PortableSHA256(); one.update(data)
        var many = PortableSHA256()
        var i = 0
        while i < data.count { let end = min(i + 37, data.count); many.update(data.subdata(in: i..<end)); i = end }
        XCTAssertEqual(one.finalizeHex(), many.finalizeHex())
        var p = PortableSHA256(); p.update(Data("The quick brown fox jumps over the lazy dog".utf8))
        XCTAssertEqual(p.finalizeHex(), "d7a8fbb307d7809469ca9abcb0082e4f8d5651e46d3cdb762d02d0bf37c9e592")
    }

    func testFileHashMatchesDataHash() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let data = Data((0..<3_000_000).map { UInt8(truncatingIfNeeded: $0 % 251) })
        try data.write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }
        XCTAssertEqual(SHA256Hasher.hex(ofFileAt: url), SHA256Hasher.hex(of: data))
        XCTAssertNil(SHA256Hasher.hex(ofFileAt: url.appendingPathExtension("missing")))
    }
}
