import Foundation

/// Blur detection: variance of the 4-neighbour Laplacian. Sharp photos have strong edges (high variance).
public enum Sharpness {
    public static func laplacianVariance(_ image: GrayImage) -> Double {
        let w = image.width, h = image.height
        guard w >= 3, h >= 3 else { return 0 }
        var sum = 0.0, sumSq = 0.0
        var count = 0.0
        image.pixels.withUnsafeBufferPointer { p in
            for y in 1..<(h - 1) {
                let row = y * w
                for x in 1..<(w - 1) {
                    let i = row + x
                    let left = Int(p[i - 1]), right = Int(p[i + 1])
                    let up = Int(p[i - w]), down = Int(p[i + w])
                    let center: Int = 4 * Int(p[i])
                    let neighbours: Int = left + right + up + down
                    let lap = Double(neighbours - center)
                    sum += lap
                    sumSq += lap * lap
                    count += 1
                }
            }
        }
        let mean = sum / count
        return max(0, sumSq / count - mean * mean)
    }

    /// Default cut-off for a ~256 px wide thumbnail; the app lets the user tune it.
    public static let defaultBlurThreshold = 60.0

    public static func isBlurry(_ image: GrayImage, threshold: Double = defaultBlurThreshold) -> Bool {
        laplacianVariance(image) < threshold
    }
}
