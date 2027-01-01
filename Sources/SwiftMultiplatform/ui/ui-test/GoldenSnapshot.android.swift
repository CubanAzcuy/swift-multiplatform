// Screenshot (golden) tests on Android: the same call as on Apple platforms (GoldenSnapshot.swift), on the pixels of captureToImage.
#if os(Android)
import Android
import SwiftMultiplatformFoundation

/// `try node.assertAgainstGolden("button_pressed")`: compares the node's picture with `__goldens__/button_pressed.android.png`
/// beside the test files. A phone has no such folder, so `swift-multiplatform android test` puts the goldens in the test app
/// and brings back what was written: a missing golden (the assertion fails once), and on a mismatch
/// `button_pressed.android.actual.png` and `.diff.png` (changed pixels in magenta). `--record` writes all goldens anew.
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
    /// `directory`: a folder on the phone to read the golden from and write to. By default the test app says where
    /// (`MC_GOLDENS_DIR`, and `MC_GOLDEN_RESULTS_DIR` for what is written).
    public static func compare(_ image: ImageBitmap, name: String, directory: String?, options: GoldenOptions,
                               file: StaticString = #filePath) throws {
        guard let goldens = directory ?? variable("MC_GOLDENS_DIR") else {
            throw ComposeTestAssertionError("Golden \(name): no folder for goldens. Run the tests with swift-multiplatform android test, or pass `directory`.")
        }
        let results = directory ?? variable("MC_GOLDEN_RESULTS_DIR") ?? goldens
        if let directory { mkdir(directory, 0o755) }
        let golden = "\(goldens)/\(name).android.png", result = "\(results)/\(name).android"
        // Recording goes on with the test, so that its later goldens are written too.
        if variable("MC_RECORD_GOLDENS") == "1" { return try write(image, "\(result).png") }
        guard let bytes = contents(golden) else {
            try write(image, "\(result).png")
            throw ComposeTestAssertionError("Recorded golden \(name).android.png; run again to compare.")
        }
        guard let expected = ImageBitmap.decodeNow(bytes) else { throw ComposeTestAssertionError("Could not read golden \(golden)") }
        guard image.width == expected.width, image.height == expected.height else {
            try write(image, "\(result).actual.png")
            throw ComposeTestAssertionError("Golden \(name): size \(image.width)×\(image.height) px, expected \(expected.width)×\(expected.height) px")
        }
        let difference = GoldenDifference(rgba(image), rgba(expected), pixelTolerance: options.pixelTolerance)
        if difference.fraction > options.maxDifferentFraction {
            try write(image, "\(result).actual.png")
            if let picture = bitmap(difference.picture, image.width, image.height) { try write(picture, "\(result).diff.png") }
            let percent = (difference.fraction * 100_000).rounded() / 1000
            throw ComposeTestAssertionError("Golden \(name): \(percent)% of pixels differ (\(difference.count)); see \(name).android.diff.png")
        }
    }

    private static func variable(_ name: String) -> String? { getenv(name).map { String(cString: $0) } }

    private static func contents(_ path: String) -> [UInt8]? {
        guard let file = fopen(path, "rb") else { return nil }
        defer { fclose(file) }
        var all: [UInt8] = [], part = [UInt8](repeating: 0, count: 65536)
        while true {
            let size = part.count, n = fread(&part, 1, size, file)
            if n == 0 { return all }
            all += part[0..<n]
        }
    }

    /// Android writes the PNG itself: Bitmap.compress.
    private static func write(_ image: ImageBitmap, _ path: String) throws {
        guard let bitmap = image.asAndroidBitmap(), let png = JavaObject.field("android.graphics.Bitmap$CompressFormat", "PNG").object,
              let stream = JavaObject("java.io.FileOutputStream", .string(path)) else {
            throw ComposeTestAssertionError("Could not write \(path)")
        }
        let written = bitmap.call("compress", .object(png), .int(100), .object(stream)).bool == true
        stream.call("close")
        if !written { throw ComposeTestAssertionError("Could not write \(path)") }
    }

    /// `image`'s pixels as RGBA bytes.
    private static func rgba(_ image: ImageBitmap) -> [UInt8] {
        var argb = [UInt32](repeating: 0, count: image.width * image.height)
        image.readPixels(&argb)
        var bytes = [UInt8](repeating: 0, count: argb.count * 4)
        for (i, p) in argb.enumerated() {
            bytes[i * 4] = UInt8(truncatingIfNeeded: p >> 16); bytes[i * 4 + 1] = UInt8(truncatingIfNeeded: p >> 8)
            bytes[i * 4 + 2] = UInt8(truncatingIfNeeded: p); bytes[i * 4 + 3] = UInt8(truncatingIfNeeded: p >> 24)
        }
        return bytes
    }

    private static func bitmap(_ rgba: [UInt8], _ width: Int, _ height: Int) -> ImageBitmap? {
        var argb = [UInt32](repeating: 0, count: width * height)
        for i in argb.indices {
            argb[i] = UInt32(rgba[i * 4 + 3]) << 24 | UInt32(rgba[i * 4]) << 16 | UInt32(rgba[i * 4 + 1]) << 8 | UInt32(rgba[i * 4 + 2])
        }
        return ImageBitmap(pixels: argb, width: width, height: height)
    }
}
#endif
