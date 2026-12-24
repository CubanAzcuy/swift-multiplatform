import ComposeFoundation
import MetalCompose
import MetalComposeRuntime
import XCTest
@testable import SharedApp

/// The WCAG contrast of the most readable ink against the commonest colour in a text's rectangle.
func contrast(_ picture: (bytes: [UInt8], width: Int, height: Int), _ frame: ComposeFoundation.CGRect) -> (ratio: Double, ink: [Int], paper: [Int])? {
    let x0 = max(0, Int(frame.minX)), x1 = min(picture.width, Int(frame.maxX.rounded(.up)))
    let y0 = max(0, Int(frame.minY)), y1 = min(picture.height, Int(frame.maxY.rounded(.up)))
    guard x1 - x0 > 3, y1 - y0 > 5 else { return nil }
    var seen: [Int: Int] = [:]
    for y in y0..<y1 {
        for x in x0..<x1 {
            let i = (y * picture.width + x) * 4
            seen[Int(picture.bytes[i]) << 16 | Int(picture.bytes[i + 1]) << 8 | Int(picture.bytes[i + 2]), default: 0] += 1
        }
    }
    func rgb(_ c: Int) -> [Int] { [c >> 16, c >> 8 & 255, c & 255] }
    func luminance(_ c: Int) -> Double {
        let l = rgb(c).map { v -> Double in let s = Double(v) / 255; return s <= 0.04045 ? s / 12.92 : pow((s + 0.055) / 1.055, 2.4) }
        return 0.2126 * l[0] + 0.7152 * l[1] + 0.0722 * l[2]
    }
    guard let paper = seen.max(by: { $0.value < $1.value })?.key else { return nil }
    let p = luminance(paper)
    var best = (ratio: 1.0, colour: paper)
    for (colour, count) in seen where count >= 3 {
        let l = luminance(colour), ratio = (max(l, p) + 0.05) / (min(l, p) + 0.05)
        if ratio > best.ratio { best = (ratio, colour) }
    }
    return (best.ratio, rgb(best.colour), rgb(paper))
}

@MainActor
final class ContrastTests: XCTestCase {
    /// Every page, light and dark, with the system set the same way: no text that is there to be read is near its background.
    func testEveryPageInBothThemes() {
        var found: [String] = []
        for screen in LabScreen.allCases {
            for light in [true, false] {
                let h = host(screen, light: light, width: 700, height: 2000)
                let picture = h.rgba()
                let mode = light ? "light" : "dark"
                if let shots { _ = h.save(png: "\(shots)/\(screen.rawValue)-\(mode).png") }
                var seen = Set<String>()
                for t in h.texts() where !t.text.trimmingCharacters(in: .whitespaces).isEmpty {
                    guard let c = contrast(picture, t.frame), c.ratio < 2.5, seen.insert(t.text).inserted else { continue }
                    found.append("\(screen.rawValue) \(mode): \(String(format: "%.1f", c.ratio)) ink \(c.ink) on \(c.paper) \"\(t.text.prefix(40))\"")
                }
                h.close()
            }
        }
        print("---- \(found.count) texts hard to read ----")
        found.forEach { print($0) }
        XCTAssertEqual(found, [])
    }
}
