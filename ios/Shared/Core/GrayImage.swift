import Foundation

/// 8-bit grayscale pixels, row-major. Built from a PhotoKit thumbnail on device and synthetically in tests.
public struct GrayImage: Equatable {
    public let width: Int
    public let height: Int
    public var pixels: [UInt8]

    public init(width: Int, height: Int, pixels: [UInt8]) {
        precondition(width > 0 && height > 0 && pixels.count == width * height, "bad GrayImage size")
        self.width = width
        self.height = height
        self.pixels = pixels
    }

    public init(width: Int, height: Int, _ value: (Int, Int) -> UInt8) {
        var p = [UInt8](repeating: 0, count: width * height)
        for y in 0..<height { for x in 0..<width { p[y * width + x] = value(x, y) } }
        self.init(width: width, height: height, pixels: p)
    }

    @inline(__always) public subscript(x: Int, y: Int) -> UInt8 { pixels[y * width + x] }

    /// Area-average resize (good enough for hashing).
    public func resized(width w: Int, height h: Int) -> GrayImage {
        var out = [UInt8](repeating: 0, count: w * h)
        for oy in 0..<h {
            let y0 = oy * height / h
            let y1 = max(y0 + 1, (oy + 1) * height / h)
            for ox in 0..<w {
                let x0 = ox * width / w
                let x1 = max(x0 + 1, (ox + 1) * width / w)
                var sum = 0
                for y in y0..<y1 { for x in x0..<x1 { sum += Int(pixels[y * width + x]) } }
                out[oy * w + ox] = UInt8(sum / ((y1 - y0) * (x1 - x0)))
            }
        }
        return GrayImage(width: w, height: h, pixels: out)
    }
}
