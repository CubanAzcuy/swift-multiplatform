import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformMaterial3
@testable import SwiftMultiplatformLab

/// A theme that changes under a live screen must leave it looking exactly like a screen built with that theme.
@MainActor
final class ThemeChangeTests: XCTestCase {
    private func pixels(_ img: UIImage) throws -> (w: Int, h: Int, data: [UInt8]) {
        let cg = try XCTUnwrap(img.cgImage), w = cg.width, h = cg.height
        var d = [UInt8](repeating: 0, count: w * h * 4)
        let ctx = CGContext(data: &d, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
        return (w, h, d)
    }

    private func scheme(_ dark: Bool, _ tint: UIColor) -> ColorScheme {
        ColorScheme.resolve(UITraitCollection(userInterfaceStyle: dark ? .dark : .light), elevated: false, highContrast: false, tint: tint)
    }

    /// Renders `content` in the final theme, directly or after a switch from the opposite one.
    private func render(_ name: String, dark: Bool, switched: Bool, _ content: @escaping () -> Void) throws -> UIImage {
        var out: UIImage?
        let isDark = mutableStateOf(switched ? !dark : dark), pink = mutableStateOf(!switched)
        try runComposeUiTest(size: CGSize(width: 402, height: 1500)) { t in
            try t.setContent {
                let s = self.scheme(isDark.value, pink.value ? .systemPink : .systemBlue)
                ComposeTheme(colorScheme: s) {
                    CompositionLocalProvider(LocalTint.provides(s.tint)) { content() }
                }
            }
            t.mainClock.advanceTimeBy(1000)
            _ = try t.onRoot().captureToImage()
            if switched {
                isDark.value = dark; pink.value = true
                t.mainClock.advanceTimeBy(1500)
            }
            out = try t.onRoot().captureToImage()
        }
        let img = try XCTUnwrap(out)
        let a = XCTAttachment(image: img); a.name = "theme-\(name)-\(switched ? "switched" : "fresh")"; a.lifetime = .keepAlways; add(a)
        return img
    }

    private func check(_ name: String, allowed: Int = 60, _ content: @escaping () -> Void) throws {
        for dark in [true, false] {
            let a = try pixels(render(name, dark: dark, switched: false, content)), b = try pixels(render(name, dark: dark, switched: true, content))
            XCTAssertEqual(a.w, b.w); XCTAssertEqual(a.h, b.h)
            var rows = Set<Int>(), n = 0
            for i in stride(from: 0, to: a.data.count, by: 4) where (0..<3).contains(where: { abs(Int(a.data[i + $0]) - Int(b.data[i + $0])) > 12 }) {
                n += 1; rows.insert(i / 4 / a.w * 1500 / a.h / 10 * 10)
            }
            XCTAssertLessThan(n, allowed, "\(name), to \(dark ? "dark" : "light"): \(n) stale pixels at y = \(rows.sorted())")
        }
    }

    func testSettings() throws { try check("settings") { SettingsTab() } }
    /// The first picture has UIKit's spinner, which it can't show, the second ours: about 1200 pixels in light.
    func testControls() throws { try check("controls", allowed: 1300) { ControlsTab() } }
    func testPresent() throws { try check("present") { PresentTab() } }
    func testMore() throws { try check("more") { MoreTab() } }
    /// A color-only change must keep the insets of everything in the modifier chain.
    func testColorChangeKeepsThePaddingInFrontOfIt() throws {
        let c = mutableStateOf(Color.red)
        try runComposeUiTest(size: CGSize(width: 100, height: 100)) { t in
            try t.setContent { Box(Modifier.size(100).background(.white).padding(30).background(c.value)) }
            for next in [Color.red, .blue] {
                c.value = next; try t.waitForIdle()
                let p = try self.pixels(try t.onRoot().captureToImage()), at = { (x: Int, y: Int) in Int(p.data[(y * p.h / 100 * p.w + x * p.w / 100) * 4 + 1]) }
                XCTAssertGreaterThan(at(15, 15), 240, "the padding stays white")
                XCTAssertLessThan(at(50, 50), 200)
            }
        }
    }

    /// Recycled and prefetched rows, scrolled out of sight while the theme changes.
    func testLazyRowsOutOfSight() throws {
        func lines(switched: Bool) throws -> UIImage {
            let isDark = mutableStateOf(!switched), state = LazyListState()
            var out: UIImage?
            try runComposeUiTest(size: CGSize(width: 402, height: 700)) { t in
                try t.setContent {
                    ComposeTheme(colorScheme: self.scheme(isDark.value, .systemBlue)) {
                        LazyColumn(Modifier.fillMaxSize().background(LocalColorScheme.current.groupedBackground), state: state) { s in
                            s.items(Array(0..<100)) { i in ListRow(title: "Row \(i)", systemImage: "star", iconColor: .blue, value: "v", showsChevron: true) }
                        }
                    }
                }
                if switched {
                    for y: CGFloat in [900, 900, -900] { _ = state.dispatchRawDelta(y); t.mainClock.advanceTimeBy(200) }
                    isDark.value = true
                    t.mainClock.advanceTimeBy(500)
                    _ = state.dispatchRawDelta(-900)
                }
                t.mainClock.advanceTimeBy(1000)
                out = try t.onRoot().captureToImage()
            }
            return try XCTUnwrap(out)
        }
        let a = try pixels(lines(switched: false)), b = try pixels(lines(switched: true))
        let n = stride(from: 0, to: a.data.count, by: 4).filter { i in (0..<3).contains { abs(Int(a.data[i + $0]) - Int(b.data[i + $0])) > 12 } }.count
        XCTAssertLessThan(n, 60, "stale pixels")
    }

    func testPushedPage() throws { try check("pushed") {
        let nav = remember { NavigationController() }
        NavigationStack(controller: nav) { Text("root") }
        LaunchedEffect(true) { _ in nav.push(animated: false) { DetailPage(title: "Detail") } }
    } }
    func testCompare() throws { try check("shadows") { ShadowCheck() } }
}
