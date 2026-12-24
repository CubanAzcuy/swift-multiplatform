import SwiftUI
import XCTest
@testable import MetalCompose

private struct Names: PreviewParameterProvider {
    var values: [String] { ["Ada", "Alan"] }
}

// Built by the real compiler for iOS, next to SwiftUI's own `#Preview`.
@Preview(name: "Hello", widthDp: 200, showBackground: true)
@PreviewLightDark
@Composable private func hostedGreeting() { Text("Greeting") }

@Preview(parameter: Names.self) @Composable private func hostedName(name: String) { Text(name) }

#Preview("Ours in Xcode's") {
    ComposePreview { PreviewHost(__preview_hostedGreeting(), __preview_hostedGreeting().previews[0]) }
}

/// What a preview's content sees.
private struct Seen: Equatable {
    var inspection = false, night = false, system = false, schemeDark = false, rtl = false
    var fontScale: CGFloat = 0, density: CGFloat = 0, width: CGFloat = 0, height: CGFloat = 0, locale = ""
    var category = UIContentSizeCategory.unspecified
    var horizontal = UIUserInterfaceSizeClass.unspecified
    var label = Color.clear, content = Color.clear

    static func now() -> Seen {
        let c = LocalConfiguration.current
        return Seen(inspection: LocalInspectionMode.current, night: c.isNightMode, system: isSystemInDarkTheme(), schemeDark: LocalColorScheme.current.isDark,
                    rtl: LocalLayoutDirection.current == .rtl, fontScale: LocalDensity.current.fontScale, density: LocalDensity.current.density,
                    width: c.screenWidthDp, height: c.screenHeightDp, locale: c.locale.identifier, category: c.contentSizeCategory,
                    horizontal: c.horizontalSizeClass, label: LocalColorScheme.current.label, content: LocalContentColor.current)
    }
}

final class PreviewHostTests: XCTestCase {
    private let size = CGSize(width: 390, height: 844)

    /// What is seen before the host, inside it and after it.
    @MainActor private func see(_ settings: PreviewSettings) throws -> (before: Seen, inside: Seen, after: Seen) {
        var before = Seen(), inside = Seen(), after = Seen()
        try runComposeUiTest(size: size) { t in
            let definition = PreviewDefinition(function: "f", file: "f", line: 1, previews: [settings]) { inside = Seen.now() }
            try t.setContent {
                Column {
                    before = Seen.now()
                    PreviewHost(definition, settings)
                    after = Seen.now()
                }
            }
        }
        return (before, inside, after)
    }

    @MainActor func testPlainPreviewOnlyTurnsOnInspectionMode() throws {
        let (before, inside, after) = try see(PreviewSettings())
        XCTAssertFalse(before.inspection); XCTAssertTrue(inside.inspection)
        var expected = before; expected.inspection = true
        XCTAssertEqual(inside, expected)
        XCTAssertEqual(before, after)
    }

    @MainActor func testEverySettingReachesTheContent() throws {
        let (before, inside, after) = try see(PreviewSettings(locale: "ar-rXB", fontScale: 1.5, uiMode: .UI_MODE_NIGHT_YES, device: "spec:width=1280dp,height=800dp,dpi=240"))
        XCTAssertEqual(before, after)
        XCTAssertFalse(before.night); XCTAssertFalse(before.rtl); XCTAssertEqual(before.fontScale, 1)
        XCTAssertTrue(inside.night); XCTAssertTrue(inside.system); XCTAssertTrue(inside.schemeDark); XCTAssertTrue(inside.rtl)
        XCTAssertNotEqual(inside.label, before.label); XCTAssertEqual(inside.content, inside.label)
        XCTAssertGreaterThan(inside.label.r, 0.9)
        XCTAssertEqual(inside.fontScale, 1.5); XCTAssertEqual(inside.category, .extraExtraExtraLarge); XCTAssertEqual(inside.locale, "ar_XB")
        XCTAssertEqual(inside.density, 1.5); XCTAssertEqual(inside.width, 1280); XCTAssertEqual(inside.height, 800); XCTAssertEqual(inside.horizontal, .regular)
    }

    @MainActor func testFontScaleSteps() {
        XCTAssertEqual(MultiPreviews.PreviewFontScale.map { previewContentSizeCategory($0.fontScale) },
                       [.small, .large, .extraLarge, .extraExtraLarge, .extraExtraExtraLarge, .accessibilityMedium, .accessibilityLarge])
    }

    /// The bounds of the tagged nodes of a preview.
    @MainActor private func bounds(_ settings: PreviewSettings, _ tags: [String], content: @escaping () -> Void) throws -> [CGRect] {
        var out: [CGRect] = []
        try runComposeUiTest(size: size) { t in
            let definition = PreviewDefinition(function: "f", file: "f", line: 1, previews: [settings], content: content)
            try t.setContent { PreviewHost(definition, settings) }
            out = try tags.map { try t.onNodeWithTag($0).getBoundsInRoot() }
        }
        return out
    }

    @MainActor func testFontScaleChangesTheHeightOfText() throws {
        for explicit in [false, true] {
            let content: () -> Void = { Text("Hg", modifier: .testTag("text"), size: explicit ? 20 : nil) }
            let normal = try bounds(PreviewSettings(), ["text"], content: content)[0].height
            let large = try bounds(PreviewSettings(fontScale: 2), ["text"], content: content)[0].height
            XCTAssertGreaterThan(large, normal * 1.5, "explicit size: \(explicit)")
        }
    }

    @MainActor func testRightToLeftMirrorsTheContent() throws {
        let content: () -> Void = { Row { Box(Modifier.size(20, 20).testTag("a")); Box(Modifier.size(20, 20).testTag("b")) } }
        let ltr = try bounds(PreviewSettings(), ["a", "b"], content: content)
        let rtl = try bounds(PreviewSettings(locale: "he"), ["a", "b"], content: content)
        XCTAssertLessThan(ltr[0].minX, ltr[1].minX)
        XCTAssertGreaterThan(rtl[0].minX, rtl[1].minX)
    }

    @MainActor func testSize() throws {
        let fill: () -> Void = { Box(Modifier.fillMaxSize().testTag("x")) }
        let fixed: () -> Void = { Box(Modifier.size(50, 40).testTag("x")) }
        XCTAssertEqual(try bounds(PreviewSettings(widthDp: 120, heightDp: 80), ["x"], content: fill)[0], CGRect(x: 0, y: 0, width: 120, height: 80))
        XCTAssertEqual(try bounds(PreviewSettings(showSystemUi: true, device: "spec:width=200dp,height=300dp"), ["x"], content: fill)[0],
                       CGRect(x: 0, y: 0, width: 200, height: 300))
        // Without showSystemUi a device doesn't size the preview, and nothing else does: the content keeps its own size.
        XCTAssertEqual(try bounds(PreviewSettings(device: "spec:width=200dp,height=300dp"), ["x"], content: fixed)[0], CGRect(x: 0, y: 0, width: 50, height: 40))
        XCTAssertEqual(try bounds(PreviewSettings(), ["x"], content: fixed)[0], CGRect(x: 0, y: 0, width: 50, height: 40))
        // Larger than the window: its own size, from the top left.
        XCTAssertEqual(try bounds(PreviewSettings(widthDp: 1280, heightDp: 900), ["x"], content: fill)[0], CGRect(x: 0, y: 0, width: 1280, height: 900))
    }

    /// The colour in the middle of an empty 100 × 100 preview, and next to it.
    @MainActor private func colours(_ settings: PreviewSettings) throws -> (inside: [Int], outside: [Int]) {
        var inside: [Int] = [], outside: [Int] = []
        try runComposeUiTest(size: size) { t in
            var s = settings; s.widthDp = 100; s.heightDp = 100
            let definition = PreviewDefinition(function: "f", file: "f", line: 1, previews: [s]) {}
            try t.setContent { Box(Modifier.fillMaxSize().background(Color(0, 1, 0))) { PreviewHost(definition, s) } }
            let image = try XCTUnwrap(try t.onRoot().captureToImage().cgImage)
            let scale = CGFloat(image.width) / size.width
            func pixel(_ x: CGFloat, _ y: CGFloat) -> [Int] {
                var px = [UInt8](repeating: 0, count: 4)
                let context = CGContext(data: &px, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: CGColorSpaceCreateDeviceRGB(),
                                        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
                context.draw(image.cropping(to: CGRect(x: x * scale, y: y * scale, width: 1, height: 1))!, in: CGRect(x: 0, y: 0, width: 1, height: 1))
                return px.prefix(3).map(Int.init)
            }
            inside = pixel(50, 50); outside = pixel(150, 150)
        }
        return (inside, outside)
    }

    private func assert(_ colour: [Int], _ expected: [Int], file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(zip(colour, expected).allSatisfy { abs($0 - $1) <= 8 } && colour.count == 3, "\(colour) instead of \(expected)", file: file, line: line)
    }

    @MainActor func testBackground() throws {
        let none = try colours(PreviewSettings())
        assert(none.inside, none.outside)
        let red = try colours(PreviewSettings(showBackground: true, backgroundColor: 0xFFFF0000))
        assert(red.inside, [255, 0, 0]); assert(red.outside, none.outside)
        assert(try colours(PreviewSettings(showBackground: true)).inside, [255, 255, 255])
        assert(try colours(PreviewSettings(showBackground: true, uiMode: .UI_MODE_NIGHT_YES)).inside, [0, 0, 0])
        assert(try colours(PreviewSettings(backgroundColor: 0xFFFF0000)).inside, none.outside)
    }

    @MainActor func testMacroDefinitions() throws {
        let greeting = __preview_hostedGreeting()
        XCTAssertEqual(greeting.previews.map(\.name), ["Hello", "Light", "Dark"])
        let name = __preview_hostedName()
        XCTAssertEqual(name.parameterCount, 2)
        try runComposeUiTest(size: size) { t in
            try t.setContent { Column { PreviewHost(greeting, greeting.previews[0]); PreviewHost(name, name.previews[0], 1) } }
            try t.onNodeWithText("Greeting").assertExists()
            try t.onNodeWithText("Alan").assertExists()
            try t.onNodeWithText("Ada").assertDoesNotExist()
        }
    }

    @MainActor func testComposePreviewIsInInspectionMode() throws {
        var inspection: Bool?
        let host = UIHostingController(rootView: ComposePreview { inspection = LocalInspectionMode.current })
        let window = UIWindow(frame: CGRect(origin: .zero, size: size))
        window.windowScene = UIApplication.shared.connectedScenes.first { $0 is UIWindowScene } as? UIWindowScene
        window.rootViewController = host
        window.isHidden = false
        defer { window.isHidden = true }
        for _ in 0..<100 where inspection == nil { RunLoop.main.run(until: Date().addingTimeInterval(0.02)) }
        XCTAssertEqual(inspection, true)
    }
}
