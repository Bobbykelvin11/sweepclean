import XCTest
@testable import SweepCleanCore

final class DuplicateGrouperTests: XCTestCase {
    func testGenericGroupingSkipsUniqueSizes() {
        var hashed: [String] = []
        let items = [("a", 10, "x"), ("b", 10, "x"), ("c", 10, "y"), ("d", 20, "x"), ("e", 0, "z"), ("f", 0, "z")]
        let groups = DuplicateGrouper.group(items, size: { Int64($0.1) }, hash: { hashed.append($0.0); return $0.2 })
        XCTAssertEqual(groups.count, 1)
        XCTAssertEqual(groups[0].items.map(\.0), ["a", "b"])
        XCTAssertFalse(hashed.contains("d"))
        XCTAssertFalse(hashed.contains("e"))
    }

    func testFolderScanFindsByteIdenticalFiles() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent("sc-" + UUID().uuidString)
        try fm.createDirectory(at: root.appendingPathComponent("sub"), withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: root) }
        let big = Data(repeating: 7, count: 120_000)
        var other = big; other[60_000] = 8
        try big.write(to: root.appendingPathComponent("a.mov"))
        try big.write(to: root.appendingPathComponent("sub/a copy.mov"))
        try other.write(to: root.appendingPathComponent("b.mov"))
        try Data("hi".utf8).write(to: root.appendingPathComponent("note.txt"))
        try Data("hidden".utf8).write(to: root.appendingPathComponent(".hidden"))

        let files = DuplicateGrouper.listFiles(in: root)
        XCTAssertEqual(files.count, 4)
        let groups = DuplicateGrouper.fileGroups(files)
        XCTAssertEqual(groups.count, 1)
        XCTAssertEqual(groups[0].files.count, 2)
        XCTAssertEqual(groups[0].reclaimable, 120_000)
        XCTAssertEqual(groups[0].extras.count, 1)
        XCTAssertEqual(groups[0].files[0].name, "a.mov") // shorter path kept when dates tie
    }

    func testGroupsSortedByReclaimable() {
        let items = [("s1", 5, "s"), ("s2", 5, "s"), ("b1", 50, "b"), ("b2", 50, "b"), ("b3", 50, "b")]
        let groups = DuplicateGrouper.group(items, size: { Int64($0.1) }, hash: { $0.2 })
        XCTAssertEqual(groups.map(\.hash), ["b", "s"])
    }
}
