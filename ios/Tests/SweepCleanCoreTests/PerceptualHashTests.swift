import XCTest
@testable import SweepCleanCore

final class PerceptualHashTests: XCTestCase {
    /// A smooth "photo": diagonal gradient plus a bright blob.
    private func scene(_ w: Int, _ h: Int, blobX: Double = 0.3, brightness: Int = 0) -> GrayImage {
        GrayImage(width: w, height: h) { x, y in
            let fx = Double(x) / Double(w), fy = Double(y) / Double(h)
            var v = 40 + 120 * fx + 60 * fy
            let d = (fx - blobX) * (fx - blobX) + (fy - 0.6) * (fy - 0.6)
            v += 80 * exp(-d * 30)
            return UInt8(max(0, min(255, Int(v) + brightness)))
        }
    }

    private func mirrored(_ img: GrayImage) -> GrayImage {
        GrayImage(width: img.width, height: img.height) { x, y in img[img.width - 1 - x, y] }
    }

    private func inverted(_ img: GrayImage) -> GrayImage {
        GrayImage(width: img.width, height: img.height, pixels: img.pixels.map { 255 - $0 })
    }

    private func checker(_ w: Int, _ h: Int) -> GrayImage {
        GrayImage(width: w, height: h) { x, y in ((x / 16 + y / 16) % 2 == 0) ? 230 : 20 }
    }

    func testResizedAndBrighterCopyHashesClose() {
        let a = PerceptualHash.dHash(scene(400, 300))
        let b = PerceptualHash.dHash(scene(200, 150))
        let c = PerceptualHash.dHash(scene(400, 300, brightness: 12))
        XCTAssertLessThanOrEqual(PerceptualHash.distance(a, b), 4)
        XCTAssertLessThanOrEqual(PerceptualHash.distance(a, c), 4)
    }

    func testDifferentImagesHashFar() {
        let base = scene(256, 256)
        let a = PerceptualHash.dHash(base)
        let m = PerceptualHash.dHash(mirrored(base))
        let inv = PerceptualHash.dHash(inverted(base))
        XCTAssertGreaterThan(PerceptualHash.distance(a, m), 16)
        XCTAssertGreaterThan(PerceptualHash.distance(a, inv), 16)
    }

    func testDistance() {
        XCTAssertEqual(PerceptualHash.distance(0, 0), 0)
        XCTAssertEqual(PerceptualHash.distance(0b1011, 0), 3)
        XCTAssertEqual(PerceptualHash.distance(.max, 0), 64)
    }

    func testClusteringKeepsLargestSharpestAndSeparatesUnrelated() {
        let h1 = PerceptualHash.dHash(scene(400, 300))
        let h2 = PerceptualHash.dHash(scene(200, 150))
        let h3 = PerceptualHash.dHash(scene(400, 300, blobX: 0.34))
        let hOther = PerceptualHash.dHash(mirrored(scene(400, 300)))
        let photos = [
            PhotoFingerprint(id: "small", hash: h2, pixelCount: 200 * 150, sharpness: 300),
            PhotoFingerprint(id: "big", hash: h1, pixelCount: 400 * 300, sharpness: 250),
            PhotoFingerprint(id: "burst", hash: h3, pixelCount: 400 * 300, sharpness: 100),
            PhotoFingerprint(id: "other", hash: hOther, pixelCount: 400 * 300, sharpness: 500),
        ]
        let clusters = SimilarityClusterer.cluster(photos, threshold: 10)
        XCTAssertEqual(clusters.count, 1)
        XCTAssertEqual(clusters[0].keeper.id, "big")
        XCTAssertEqual(Set(clusters[0].extras.map(\.id)), ["small", "burst"])
        XCTAssertFalse(clusters[0].members.contains { $0.id == "other" })
    }

    func testExactDuplicateFlagAndTransitiveClusters() {
        let photos = [
            PhotoFingerprint(id: "a", hash: 0, pixelCount: 10, sharpness: 1),
            PhotoFingerprint(id: "b", hash: 0b1, pixelCount: 10, sharpness: 2),
            PhotoFingerprint(id: "c", hash: 0xFFFF_0000_0000_0000, pixelCount: 10, sharpness: 1),
            PhotoFingerprint(id: "d", hash: 0xFFFF_0000_0000_0000, pixelCount: 10, sharpness: 1),
        ]
        let clusters = SimilarityClusterer.cluster(photos, threshold: 4, exactThreshold: 1)
        XCTAssertEqual(clusters.count, 2)
        XCTAssertTrue(clusters.allSatisfy { $0.isExactDuplicate })
        let ab = clusters.first { $0.members.contains { $0.id == "a" } }!
        XCTAssertEqual(ab.keeper.id, "b") // same size, sharper wins
        XCTAssertTrue(SimilarityClusterer.cluster([photos[0]]).isEmpty)
    }

    func testBlurDetection() {
        let sharp = checker(128, 128)
        var blurred = sharp
        // box blur 3 passes
        for _ in 0..<3 {
            var out = blurred.pixels
            for y in 1..<127 { for x in 1..<127 {
                var s = 0
                for dy in -1...1 { for dx in -1...1 { s += Int(blurred[x + dx, y + dy]) } }
                out[y * 128 + x] = UInt8(s / 9)
            } }
            blurred = GrayImage(width: 128, height: 128, pixels: out)
        }
        let flat = GrayImage(width: 64, height: 64) { _, _ in 128 }
        XCTAssertGreaterThan(Sharpness.laplacianVariance(sharp), Sharpness.laplacianVariance(blurred) * 3)
        XCTAssertEqual(Sharpness.laplacianVariance(flat), 0, accuracy: 1e-9)
        XCTAssertTrue(Sharpness.isBlurry(flat))
        XCTAssertFalse(Sharpness.isBlurry(sharp))
    }
}
