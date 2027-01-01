// The part of the screenshot (golden) tests that is the same on every platform: how far apart two pictures may be, and where they differ.
public struct GoldenOptions {
    /// Per-channel difference (0…255) under which a pixel counts as equal (GPU rounding).
    public var pixelTolerance: Int = 3
    /// Fraction of pixels allowed to differ.
    public var maxDifferentFraction: Double = 0.001
    public init(pixelTolerance: Int = 3, maxDifferentFraction: Double = 0.001) {
        self.pixelTolerance = pixelTolerance; self.maxDifferentFraction = maxDifferentFraction
    }
}

/// Where two pictures of one size differ.
struct GoldenDifference {
    /// How many pixels differ, and what part of all of them that is.
    let count: Int, fraction: Double
    /// The differing pixels in magenta over the first picture, dimmed. RGBA.
    let picture: [UInt8]

    /// `a` and `b`: four bytes a pixel, RGBA, and as many of them.
    init(_ a: [UInt8], _ b: [UInt8], pixelTolerance: Int) {
        var picture = [UInt8](repeating: 0, count: a.count)
        var count = 0
        for i in stride(from: 0, to: a.count, by: 4) {
            var differs = false
            for c in 0..<4 where abs(Int(a[i + c]) - Int(b[i + c])) > pixelTolerance { differs = true }
            if differs {
                count += 1
                picture[i] = 255; picture[i + 2] = 255
            } else {
                let g = UInt8((Int(a[i]) + Int(a[i + 1]) + Int(a[i + 2])) / 9)   // dimmed context
                picture[i] = g; picture[i + 1] = g; picture[i + 2] = g
            }
            picture[i + 3] = 255
        }
        self.count = count
        self.fraction = Double(count) / Double(max(1, a.count / 4))
        self.picture = picture
    }
}
