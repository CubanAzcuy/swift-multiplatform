// Apple only: there is no capture of a headless ComposeView on Android or Linux yet.
#if canImport(UIKit)
import UIKit

/// Screenshot (golden) tests on the Metal output, as Compose's screenshot-testing libraries
/// (Roborazzi / Paparazzi style): `try node.assertAgainstGolden("button_pressed")`.
///
/// Goldens are PNGs in `directory` (default: `__goldens__` next to the test file). A missing golden is
/// written and the assertion fails once ("recorded"). Set `MC_RECORD_GOLDENS=1` in the test scheme's
/// environment to re-record all. On a mismatch, `<name>.actual.png` and `<name>.diff.png` (changed pixels in
/// magenta) are written next to the golden.
public struct GoldenOptions {
    /// Per-channel difference (0…255) under which a pixel counts as equal (GPU rounding).
    public var pixelTolerance: Int = 3
    /// Fraction of pixels allowed to differ.
    public var maxDifferentFraction: Double = 0.001
    public init(pixelTolerance: Int = 3, maxDifferentFraction: Double = 0.001) {
        self.pixelTolerance = pixelTolerance; self.maxDifferentFraction = maxDifferentFraction
    }
}

extension SemanticsNodeInteraction {
    @discardableResult
    public func assertAgainstGolden(_ name: String, directory: String? = nil, options: GoldenOptions = GoldenOptions(),
                                    file: StaticString = #filePath) throws -> Self {
        let image = try captureToImage()
        try GoldenSnapshot.compare(image, name: name, directory: directory, options: options, file: file)
        return self
    }
}

public enum GoldenSnapshot {
    public static func compare(_ image: UIImage, name: String, directory: String?, options: GoldenOptions,
                               file: StaticString = #filePath) throws {
        let dir = directory ?? (URL(fileURLWithPath: "\(file)").deletingLastPathComponent().appendingPathComponent("__goldens__").path)
        try FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
        let golden = URL(fileURLWithPath: dir).appendingPathComponent("\(name).png")
        guard let png = image.pngData() else { throw ComposeTestAssertionError("Could not encode \(name)") }
        let record = ProcessInfo.processInfo.environment["MC_RECORD_GOLDENS"] == "1"
        if record || !FileManager.default.fileExists(atPath: golden.path) {
            try png.write(to: golden)
            throw ComposeTestAssertionError("Recorded golden \(golden.path); run again to compare.")
        }
        guard let ref = UIImage(contentsOfFile: golden.path), let a = rgba(image), let b = rgba(ref) else {
            throw ComposeTestAssertionError("Could not read golden \(golden.path)")
        }
        guard a.w == b.w, a.h == b.h else {
            try png.write(to: golden.deletingPathExtension().appendingPathExtension("actual.png"))
            throw ComposeTestAssertionError("Golden \(name): size \(a.w)×\(a.h) px, expected \(b.w)×\(b.h) px")
        }
        var diff = [UInt8](repeating: 0, count: a.px.count)
        var bad = 0
        for i in stride(from: 0, to: a.px.count, by: 4) {
            var differs = false
            for c in 0..<4 where abs(Int(a.px[i + c]) - Int(b.px[i + c])) > options.pixelTolerance { differs = true }
            if differs {
                bad += 1
                diff[i] = 255; diff[i + 1] = 0; diff[i + 2] = 255; diff[i + 3] = 255
            } else {
                let g = UInt8((Int(a.px[i]) + Int(a.px[i + 1]) + Int(a.px[i + 2])) / 9)   // dimmed context
                diff[i] = g; diff[i + 1] = g; diff[i + 2] = g; diff[i + 3] = 255
            }
        }
        let fraction = Double(bad) / Double(max(1, a.w * a.h))
        if fraction > options.maxDifferentFraction {
            try png.write(to: golden.deletingPathExtension().appendingPathExtension("actual.png"))
            if let d = makeImage(diff, a.w, a.h)?.pngData() { try d.write(to: golden.deletingPathExtension().appendingPathExtension("diff.png")) }
            throw ComposeTestAssertionError(String(format: "Golden %@: %.3f%% of pixels differ (%d); see %@.diff.png",
                                                   name, fraction * 100, bad, golden.deletingPathExtension().path))
        }
    }

    static func rgba(_ img: UIImage) -> (px: [UInt8], w: Int, h: Int)? {
        guard let cg = img.cgImage else { return nil }
        let w = cg.width, h = cg.height
        var px = [UInt8](repeating: 0, count: w * h * 4)
        // The context holds the pointer: it is only good inside this call.
        let drawn = px.withUnsafeMutableBytes { raw -> Bool in
            guard let ctx = CGContext(data: raw.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                      space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
            return true
        }
        return drawn ? (px, w, h) : nil
    }

    static func makeImage(_ px: [UInt8], _ w: Int, _ h: Int) -> UIImage? {
        var data = px
        let made = data.withUnsafeMutableBytes { raw -> CGImage? in
            CGContext(data: raw.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                      space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)?.makeImage()
        }
        return made.map { UIImage(cgImage: $0) }
    }
}
#endif
