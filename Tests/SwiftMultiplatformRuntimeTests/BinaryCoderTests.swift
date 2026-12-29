import XCTest
import SwiftMultiplatformRuntime

private struct Sample: Codable, Equatable {
    enum Kind: Codable, Equatable { case plain, numbered(Int) }
    var name: String, count: Int, share: Double, on: Bool
    var maybe: String?
    var tags: [String], numbers: [Int64], raw: [UInt8]
    var kinds: [Kind], map: [String: Int], big: UInt64
}

final class BinaryCoderTests: XCTestCase {
    func testRoundTrip() throws {
        let s = Sample(name: "é and 漢", count: -5, share: 0.25, on: true, maybe: nil, tags: ["a", ""], numbers: [.min, .max],
                       raw: [0, 255], kinds: [.plain, .numbered(3)], map: ["b": 2, "a": 1], big: .max)
        let bytes = try BinaryCoder.encode(s)
        XCTAssertEqual(try BinaryCoder.decode(Sample.self, from: bytes), s)
        XCTAssertEqual(try BinaryCoder.encode(s), bytes, "the same bytes every time")
    }

    /// The bytes Kotlin has to read and write alike.
    func testFormat() {
        let value = BinaryValue.map(["b": .list([.int(1), .null, .bool(true)]), "a": .string("x")])
        XCTAssertEqual(value.encoded(), [7, 2, 0, 0, 0,
                                         1, 0, 0, 0, 97, 4, 1, 0, 0, 0, 120,
                                         1, 0, 0, 0, 98, 6, 3, 0, 0, 0, 2, 1, 0, 0, 0, 0, 0, 0, 0, 0, 1, 1])
        XCTAssertEqual(BinaryValue.decode(value.encoded()), value)
    }

    func testWhatIsEncodedCanBeDecoded() {
        var value = BinaryValue.int(1)
        for _ in 0..<70 { value = .list([value]) }
        XCTAssertEqual(BinaryValue.decode(value.encoded()), value)
    }

    func testDamagedBytesAreRefused() {
        let good = BinaryValue.list([.string("hello"), .double(1.5)]).encoded()
        for n in 0..<good.count { XCTAssertNil(BinaryValue.decode(Array(good.prefix(n)))) }
        XCTAssertNil(BinaryValue.decode(good + [0]))
        XCTAssertNil(BinaryValue.decode([6, 255, 255, 255, 255]))
        XCTAssertNil(BinaryValue.decode([99]))
    }

    /// A length is up to 2^32 - 1, more than an `Int` of 32 bits holds: it is refused, not turned into one.
    func testALengthBeyondTheBytesIsRefused() {
        for tag: UInt8 in [4, 5, 6, 7] {      // text, bytes, list, map
            XCTAssertNil(BinaryValue.decode([tag, 255, 255, 255, 255]), "\(tag)")
            XCTAssertNil(BinaryValue.decode([tag, 0, 0, 0, 128, 0]), "\(tag)")
        }
    }
}
