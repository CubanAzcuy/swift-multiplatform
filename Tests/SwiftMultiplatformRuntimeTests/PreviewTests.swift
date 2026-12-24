import SwiftMultiplatformRuntime
import XCTest

private struct Numbers: PreviewParameterProvider {
    var values: [Int] { [10, 20, 30] }
    func getDisplayName(_ index: Int) -> String? { index == 0 ? "ten" : "" }
}
private struct Endless: PreviewParameterProvider {
    var values: UnfoldSequence<Int, (Int?, Bool)> { sequence(first: 0) { $0 + 1 } }
}
nonisolated(unsafe) private var shown: [String] = []
private let ownGroup = [PreviewSettings(name: "narrow", widthDp: 200)]

// Real expansions, built by the compiler: several attributes, file-level references, a provider, access levels, static methods.
@Preview @Composable private func plainPreview() { shown.append("plain") }
@Preview(name: "a", group: "g", fontScale: 1.5, backgroundColor: 0xFFFF0000, uiMode: .UI_MODE_NIGHT_YES, device: Devices.PIXEL_5)
@Composable
@PreviewLightDark
@Previews(ownGroup)
func mixedPreview() { shown.append("mixed") }
@Preview(parameter: Numbers.self, limit: 2) @Composable func numberPreview(value: Int) { shown.append("\(value)") }
@PreviewFontScale(parameter: Endless.self, limit: 4) @Composable fileprivate func endlessPreview(_ value: Int) { shown.append("\(value)") }
@PreviewScreenSizes @PreviewDynamicColors @PreviewPlatforms @Composable public func allPreview() {}
private enum Screens {
    @Preview @MainActor @Composable static func screen() { shown.append("static") }
}

final class PreviewTests: XCTestCase {
    func testDefaults() {
        let s = PreviewSettings()
        XCTAssertEqual([s.name, s.group, s.locale, s.device], ["", "", "", ""])
        XCTAssertEqual([s.apiLevel, s.widthDp, s.heightDp, s.wallpaper], [-1, -1, -1, -1])
        XCTAssertEqual(s.fontScale, 1); XCTAssertEqual(s.backgroundColor, 0); XCTAssertEqual(s.uiMode.rawValue, 0)
        XCTAssertFalse(s.showSystemUi); XCTAssertFalse(s.showBackground); XCTAssertNil(s.platform)
        let e = s.environment
        XCTAssertNil(e.widthDp); XCTAssertNil(e.screenWidthDp); XCTAssertNil(e.density); XCTAssertNil(e.isNightMode)
        XCTAssertNil(e.localeIdentifier); XCTAssertNil(e.isRightToLeft); XCTAssertEqual(e.fontScale, 1); XCTAssertFalse(e.showBackground)
    }

    /// The lists of androidx's MultiPreviews.kt.
    func testMultiPreviewsAsGoogleHasThem() {
        XCTAssertEqual(MultiPreviews.PreviewLightDark.map(\.name), ["Light", "Dark"])
        XCTAssertEqual(MultiPreviews.PreviewLightDark.map(\.uiMode.rawValue), [0, 0x21])
        XCTAssertEqual(MultiPreviews.PreviewFontScale.map(\.fontScale), [0.85, 1, 1.15, 1.3, 1.5, 1.8, 2])
        XCTAssertEqual(MultiPreviews.PreviewFontScale.map(\.name), ["85%", "100%", "115%", "130%", "150%", "180%", "200%"])
        XCTAssertEqual(MultiPreviews.PreviewScreenSizes.map(\.name), ["Phone", "Phone - Landscape", "Unfolded Foldable", "Tablet", "Tablet - Landscape", "Desktop"])
        XCTAssertTrue(MultiPreviews.PreviewScreenSizes.allSatisfy(\.showSystemUi))
        XCTAssertEqual(MultiPreviews.PreviewScreenSizes.map { Devices.parse($0.device).map { [Int($0.widthDp), Int($0.heightDp), $0.dpi] } },
                       [[411, 891, 420], [891, 411, 420], [673, 841, 420], [800, 1280, 240], [1280, 800, 240], [1920, 1080, 160]])
        XCTAssertEqual(MultiPreviews.PreviewDynamicColors.map(\.name), ["Red", "Blue", "Green", "Yellow"])
        XCTAssertEqual(MultiPreviews.PreviewDynamicColors.map(\.wallpaper), [0, 2, 1, 3])
        XCTAssertEqual(MultiPreviews.PreviewPlatforms.map(\.platform), PreviewPlatform.allCases.map { $0 })
        XCTAssertTrue(MultiPreviews.PreviewPlatforms.allSatisfy { Devices.parse($0.device) != nil })
    }

    func testDevices() {
        XCTAssertEqual(Devices.parse(Devices.PIXEL_5), PreviewDevice(widthDp: 393, heightDp: 851, dpi: 440))
        XCTAssertEqual(Devices.parse(Devices.NEXUS_7)?.widthDp, 601)
        XCTAssertEqual(Devices.parse(Devices.NEXUS_10)?.widthDp, 1280)
        XCTAssertEqual(Devices.parse("name:Pixel 3 XL"), Devices.parse(Devices.PIXEL_3_XL))
        XCTAssertEqual(Devices.parse(Devices.PHONE), PreviewDevice(widthDp: 411, heightDp: 891, dpi: 420))
        XCTAssertEqual(Devices.parse("spec:width=1080px,height=2160px,dpi=480"), PreviewDevice(widthDp: 360, heightDp: 720, dpi: 480))
        XCTAssertEqual(Devices.parse("spec: width=100dp, height=200dp, orientation=landscape")?.widthDp, 200)
        XCTAssertEqual(Devices.parse("spec:parent=pixel_5,orientation=landscape"), PreviewDevice(widthDp: 851, heightDp: 393, dpi: 440))
        for constant in [Devices.PIXEL, Devices.PIXEL_10A, Devices.PIXEL_FOLD, Devices.PIXEL_TABLET, Devices.AUTOMOTIVE_1024p, Devices.WEAR_OS_SQUARE,
                         Devices.FOLDABLE, Devices.TABLET, Devices.DESKTOP, Devices.TV_720p, Devices.TV_1080p] {
            XCTAssertNotNil(Devices.parse(constant), constant)
        }
    }

    func testBadDeviceStrings() {
        for bad in [Devices.DEFAULT, "pixel_5", "id:nothing", "name:", "spec:", "spec:width=100dp", "spec:width=100,height=200dp", "spec:width=-1dp,height=2dp",
                    "spec:width=0dp,height=2dp", "spec:width=xdp,height=2dp", "spec:width=1dp,height=2dp,dpi=0", "spec:width=1dp,height=2dp,dpi=a",
                    "spec:width=1dp,height=2dp,orientation=up", "spec:width=1dp,height=2dp,", "spec:width=1dp,width=2dp,height=2dp",
                    "spec:width=1dp,height", "spec:parent=nothing", "spec:width=infdp,height=2dp", "spec:width=nandp,height=2dp"] {
            XCTAssertNil(Devices.parse(bad), bad)
        }
    }

    func testEnvironment() {
        var e = PreviewSettings(widthDp: 100, device: Devices.PIXEL_5).environment
        XCTAssertEqual(e.widthDp, 100); XCTAssertNil(e.heightDp); XCTAssertEqual(e.screenWidthDp, 100); XCTAssertEqual(e.screenHeightDp, 851)
        XCTAssertEqual(e.density, 2.75)
        e = PreviewSettings(showSystemUi: true, device: Devices.PIXEL_5).environment
        XCTAssertEqual(e.widthDp, 393); XCTAssertEqual(e.heightDp, 851); XCTAssertTrue(e.showBackground)
        for (locale, identifier, rtl) in [("fr-rFR", "fr_FR", false), ("ar", "ar", true), ("ar-rXB", "ar_XB", true), ("en-XB", "en_XB", true),
                                          ("iw_IL", "iw_IL", true), ("pa-Arab-PK", "pa_Arab_PK", true), ("ar-Latn", "ar_Latn", false)] {
            let e = PreviewSettings(locale: locale).environment
            XCTAssertEqual(e.localeIdentifier, identifier, locale); XCTAssertEqual(e.isRightToLeft, rtl, locale)
        }
        XCTAssertEqual(PreviewSettings(uiMode: .UI_MODE_NIGHT_NO).environment.isNightMode, false)
        XCTAssertEqual(PreviewSettings(uiMode: .UI_MODE_NIGHT_YES | .UI_MODE_TYPE_TELEVISION).environment.isNightMode, true)
        XCTAssertNil(PreviewSettings(uiMode: .UI_MODE_TYPE_CAR).environment.isNightMode)
        XCTAssertEqual(PreviewSettings(fontScale: 0).environment.fontScale, 1)
    }

    func testExpandedDefinitions() {
        shown = []
        let plain = __preview_plainPreview()
        XCTAssertEqual(plain.function, "plainPreview"); XCTAssertTrue(plain.file.hasSuffix("/PreviewTests.swift"), plain.file)
        XCTAssertGreaterThan(plain.line, 0); XCTAssertEqual(plain.previews, [PreviewSettings()]); XCTAssertEqual(plain.parameterCount, 1)
        let mixed = __preview_mixedPreview()
        XCTAssertEqual(mixed.previews.map(\.name), ["a", "Light", "Dark", "narrow"])
        XCTAssertEqual(mixed.previews[0].backgroundColor, 0xFFFF0000)
        XCTAssertEqual(__preview_allPreview().previews.count, 6 + 4 + 6)
        XCTAssertEqual(__preview_endlessPreview().previews.count, 7)
        XCTAssertEqual(Screens.__preview_screen().function, "screen")
    }

    func testProviderAndLimit() {
        let numbers = __preview_numberPreview()
        XCTAssertEqual(numbers.parameterCount, 2)
        XCTAssertEqual(numbers.parameterName(0), "ten"); XCTAssertNil(numbers.parameterName(1)); XCTAssertNil(numbers.parameterName(2))
        XCTAssertEqual(__preview_endlessPreview().parameterCount, 4)
        XCTAssertEqual(Numbers().count, 3)
        for (limit, count) in [(Int.max, 3), (0, 0), (-1, 0), (1, 1)] {
            let d = PreviewDefinition(function: "f", file: "f", line: 1, previews: [], provider: Numbers.self, limit: limit) { _ in }
            XCTAssertEqual(d.parameterCount, count, "\(limit)")
        }
    }

    /// The generated closure calls the function with the value, inside a composition.
    @MainActor func testContentCallsTheFunction() {
        shown = []
        let root = TNode("root")
        let composition = Composition(rootNode: root, applier: TApplier(root), recomposer: Recomposer())
        composition.setContent {
            __preview_plainPreview().content()
            __preview_numberPreview().content(1)
            __preview_numberPreview().content(5)
            __preview_endlessPreview().content(3)
        }
        composition.dispose()
        XCTAssertEqual(shown, ["plain", "20", "3"])
    }
}
