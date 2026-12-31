import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

/// What the file by file comparison with Compose 1.13.1 found in ui-text/font.
@MainActor
final class CompareFontTests: XCTestCase {
    private final class Loader: TypefaceLoader {
        var blocking: String?, async: String?, fails = false
        var loads = 0
        func loadBlocking(_ font: AndroidFont) throws -> Typeface? { blocking.map { Typeface(name: $0) } }
        func awaitLoad(_ font: AndroidFont) async throws -> Typeface? {
            loads += 1
            try await Task.sleep(nanoseconds: 20_000_000)
            if fails { throw FontLoadError(font: Font(font), reason: "test") }
            return async.map { Typeface(name: $0) }
        }
    }

    private func width(_ family: FontFamily) -> CGFloat {
        TextMeasurer().measure("iiiiiiiiiiiiiiii", style: TextStyle(fontSize: 20.sp, fontFamily: family)).size.width
    }
    private var plain: CGFloat { width(.Default) }
    private var courier: CGFloat { width(FontFamily(Font("Courier"))) }

    /// Waits until `done`, so a loaded machine is given its time.
    private func arrive(_ done: () -> Bool) async throws {
        for _ in 0..<500 where !done() { try await Task.sleep(nanoseconds: 10_000_000) }
    }

    func testAsyncShowsFallbackThenTheFont() async throws {
        let loader = Loader(); loader.async = "Courier"
        let family = FontFamily(Font(AndroidFont(loadingStrategy: .Async, typefaceLoader: loader)))
        let resolver = createFontFamilyResolver()
        let state = resolver.resolve(family)
        XCTAssertNil(state.value.face)
        let before = FontLoads.generation.value
        XCTAssertEqual(width(family), plain, accuracy: 0.01)
        try await arrive { state.value.face != nil }
        XCTAssertNotNil(state.value.face)
        XCTAssertGreaterThan(FontLoads.generation.value, before)
        XCTAssertEqual(width(family), courier, accuracy: 0.01)
        XCTAssertEqual(loader.loads, 1)
    }

    func testFailureIsReportedAndTheFallbackStays() async throws {
        let loader = Loader(); loader.fails = true
        let family = FontFamily(Font(AndroidFont(loadingStrategy: .Async, typefaceLoader: loader)))
        var failures: [Error] = []
        let resolver = createFontFamilyResolver(onError: { failures.append($0) })
        _ = resolver.resolve(family)
        try await arrive { !failures.isEmpty }
        XCTAssertEqual(failures.count, 1)
        XCTAssertEqual(width(family), plain, accuracy: 0.01)
        XCTAssertEqual(loader.loads, 1)
    }

    func testOptionalLocalAndOrder() {
        let missing = Font("NoSuchFontAnywhere", loadingStrategy: .OptionalLocal)
        XCTAssertEqual(width(FontFamily(missing, Font("Courier"))), courier, accuracy: 0.01)
        let loader = Loader(); loader.blocking = "Courier"
        XCTAssertEqual(width(FontFamily(Font(AndroidFont(loadingStrategy: .Blocking, typefaceLoader: loader)))), courier, accuracy: 0.01)
    }

    func testPreload() async throws {
        let loader = Loader(); loader.async = "Courier"
        let family = FontFamily(Font(AndroidFont(loadingStrategy: .Async, typefaceLoader: loader)))
        try await createFontFamilyResolver().preload(family)
        XCTAssertEqual(width(family), courier, accuracy: 0.01)
        XCTAssertEqual(loader.loads, 1)
    }

#if canImport(UIKit)
    func testLoadedAndGenericFamilies() {
        XCTAssertEqual(width(FontFamily(Typeface(name: "Courier"))), courier, accuracy: 0.01)
        XCTAssertEqual(width(FontFamily(Typeface(ctFont: CTFontCreateWithName("Courier" as CFString, 4, nil)))), courier, accuracy: 0.01)
        XCTAssertEqual(FontFamily.SansSerif.name, "sans-serif")
        XCTAssertEqual(FontFamily.Cursive.name, "cursive")
        XCTAssertNil(FontFamily.Default.name)
        XCTAssertNotEqual(FontFamily.SansSerif, FontFamily.Default)
        XCTAssertEqual(width(.SansSerif), plain, accuracy: 0.01)
        XCTAssertEqual(Font("x", variationSettings: FontVariation.Settings(FontVariation.opticalSizing(12.sp))).densityAxes, ["opsz"])
    }
#endif
}
