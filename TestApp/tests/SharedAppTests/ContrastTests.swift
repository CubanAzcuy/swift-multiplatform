import SwiftMultiplatformFoundation
import SwiftMultiplatform
import SwiftMultiplatformMaterial3
import SwiftMultiplatformRuntime
import XCTest
@testable import SharedApp

/// The WCAG contrast of the most readable ink against the commonest colour in a text's rectangle.
func contrast(_ picture: (bytes: [UInt8], width: Int, height: Int), _ frame: SwiftMultiplatformFoundation.CGRect) -> (ratio: Double, ink: [Int], paper: [Int])? {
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
    // The ratio that a few pixels reach, strongest first: a thin glyph is all soft edges, with few pixels of any one colour.
    let inks = seen.map { colour, count -> (ratio: Double, colour: Int, count: Int) in
        let l = luminance(colour)
        return ((max(l, p) + 0.05) / (min(l, p) + 0.05), colour, count)
    }.sorted { $0.ratio > $1.ratio }
    var pixels = 0, best = (ratio: 1.0, colour: paper)
    for ink in inks {
        pixels += ink.count
        if pixels >= 4 { best = (ink.ratio, ink.colour); break }
    }
    return (best.ratio, rgb(best.colour), rgb(paper))
}

@MainActor
final class ContrastTests: XCTestCase {
    /// Every page, light and dark, with the system set the same way: no text that is there to be read is near its background.
    func testEveryPageInBothThemes() {
        var found: [String] = [], measured = 0
        for screen in LabScreen.allCases {
            for light in [true, false] {
                let h = host(screen, light: light, width: 700, height: 2000, density: 2)       // as a screen: thin glyphs have whole pixels
                let picture = h.rgba()
                let mode = light ? "light" : "dark"
                if let shots { _ = h.save(png: "\(shots)/\(screen.rawValue)-\(mode).png") }
                var seen = Set<String>()
                // Disabled content is meant to be faint (Material draws it at 38 % of its colour): left out.
                for t in h.texts() where t.enabled && !t.text.trimmingCharacters(in: .whitespaces).isEmpty {
                    // The rows under the haze page's bottom bar (its last 140 dp) are there to be blurred.
                    if screen == .haze && t.text.hasPrefix("Row ") && t.frame.minY > (2000 - 140) * 2 { continue }
                    // The glass tray draws the tabs that are not chosen at 60 %, on glass over a picture that is the same in both themes.
                    if screen == .glass && (t.text == "Films" || t.text == "Series") { continue }
                    guard let c = contrast(picture, t.frame) else { continue }
                    measured += 1
                    guard c.ratio < 2.5, seen.insert(t.text).inserted else { continue }
                    found.append("\(screen.rawValue) \(mode): \(String(format: "%.1f", c.ratio)) ink \(c.ink) on \(c.paper) \"\(t.text.prefix(40))\"")
                }
                h.close()
            }
        }
        print("---- \(found.count) texts hard to read ----")
        found.forEach { print($0) }
        XCTAssertGreaterThan(measured, LabScreen.allCases.count * 2, "hardly any text was measured")
        XCTAssertEqual(found, [])
    }
}
