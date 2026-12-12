import XCTest
@testable import SweepCleanCore

final class ByteFormatTests: XCTestCase {
    func testBytes() {
        XCTAssertEqual(ByteFormat.string(0), "0 B")
        XCTAssertEqual(ByteFormat.string(999), "999 B")
    }
    func testUnits() {
        XCTAssertEqual(ByteFormat.string(1_000), "1 KB")
        XCTAssertEqual(ByteFormat.string(1_500), "1.5 KB")
        XCTAssertEqual(ByteFormat.string(25_000_000), "25 MB")
        XCTAssertEqual(ByteFormat.string(128_000_000_000), "128 GB")
        XCTAssertEqual(ByteFormat.string(1_250_000_000), "1.2 GB")
        XCTAssertEqual(ByteFormat.string(2_000_000_000_000), "2 TB")
    }
    func testNegative() {
        XCTAssertEqual(ByteFormat.string(-2_000), "-2 KB")
    }
}
