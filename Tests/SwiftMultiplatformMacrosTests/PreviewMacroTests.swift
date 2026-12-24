import SwiftParser
import SwiftSyntax
import SwiftSyntaxMacroExpansion
import SwiftSyntaxMacros
import XCTest
@testable import SwiftMultiplatformMacros

final class PreviewMacroTests: XCTestCase {
    /// Expands the preview attributes only (`@Composable` stays as written) and gives the text and the messages.
    private func expand(_ source: String) -> (code: String, errors: [String]) {
        let file = Parser.parse(source: source)
        let context = BasicMacroExpansionContext(sourceFiles: [file: .init(moduleName: "App", fullFilePath: "/src/Card.swift")])
        var macros: [String: Macro.Type] = [:]
        for name in ["Preview", "Previews", "PreviewLightDark", "PreviewFontScale", "PreviewScreenSizes", "PreviewDynamicColors", "PreviewPlatforms"] {
            macros[name] = PreviewMacro.self
        }
        let out = file.expand(macros: macros) { BasicMacroExpansionContext(sharingWith: context, lexicalContext: $0.allMacroLexicalContexts()) }
        return (out.description, context.diagnostics.map(\.message))
    }

    private func peer(_ source: String, _ file: StaticString = #filePath, _ line: UInt = #line) -> String {
        let (code, errors) = expand(source)
        XCTAssertEqual(errors, [], file: file, line: line)
        XCTAssertFalse(Parser.parse(source: code).hasError, code, file: file, line: line)
        // The expander breaks closures over lines as it likes.
        return code.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    private func error(_ source: String, _ text: String, _ file: StaticString = #filePath, _ line: UInt = #line) {
        let (code, errors) = expand(source)
        XCTAssertEqual(errors.count, 1, "\(errors)", file: file, line: line)
        XCTAssertTrue(errors.first?.contains(text) == true, "\(errors)", file: file, line: line)
        XCTAssertFalse(code.contains("__preview_"), code, file: file, line: line)
    }

    private func count(_ needle: String, _ text: String) -> Int { text.components(separatedBy: needle).count - 1 }

    func testOnePreview() {
        let code = peer("""
        @Preview
        @Composable
        func Card() {}
        """)
        XCTAssertTrue(code.contains("#if DEBUG func __preview_Card() -> SwiftMultiplatformRuntime.PreviewDefinition {"), code)
        XCTAssertTrue(code.contains("function: \"Card\", file: \"/src/Card.swift\", line: 3, previews: [SwiftMultiplatformRuntime.PreviewSettings()], content: { Card() })"), code)
        XCTAssertTrue(code.contains("#endif"))
    }

    func testArgumentsAreHandedOn() {
        let code = peer("""
        @Preview(name: "Dark", widthDp: 200, uiMode: .UI_MODE_NIGHT_YES, device: Devices.PIXEL_5)
        @Composable func Card() {}
        """)
        XCTAssertTrue(code.contains("PreviewSettings(name: \"Dark\", widthDp: 200, uiMode: .UI_MODE_NIGHT_YES, device: Devices.PIXEL_5)]"), code)
    }

    func testComposableBeforeOrAfter() {
        for source in ["@Composable\n@Preview\nfunc Card() {}", "@Preview\n@Composable\nfunc Card() {}"] {
            XCTAssertEqual(count("func __preview_Card()", peer(source)), 1)
        }
    }

    func testSeveralWriteOneFunctionInOrder() {
        let code = peer("""
        @Preview(name: "a")
        @Composable
        @Preview(name: "b")
        @Preview(name: "c")
        func Card() {}
        """)
        XCTAssertEqual(count("func __preview_Card()", code), 1, code)
        XCTAssertTrue(code.contains("previews: [SwiftMultiplatformRuntime.PreviewSettings(name: \"a\"), SwiftMultiplatformRuntime.PreviewSettings(name: \"b\"), SwiftMultiplatformRuntime.PreviewSettings(name: \"c\")]"), code)
    }

    func testSameAttributeTwiceStillWritesOnce() {
        let code = peer("@Preview @Preview @Composable func Card() {}")
        XCTAssertEqual(count("func __preview_Card()", code), 1, code)
    }

    func testMixedAttributesAndOwnGroups() {
        let code = peer("""
        @PreviewLightDark
        @Preview(name: "x")
        @Previews(MyGroup)
        @PreviewFontScale
        @PreviewScreenSizes
        @PreviewDynamicColors
        @PreviewPlatforms
        @Composable func Card() {}
        """)
        XCTAssertEqual(count("func __preview_Card()", code), 1, code)
        XCTAssertTrue(code.contains("previews: ([SwiftMultiplatformRuntime.MultiPreviews.PreviewLightDark, [SwiftMultiplatformRuntime.PreviewSettings(name: \"x\")], MyGroup, SwiftMultiplatformRuntime.MultiPreviews.PreviewFontScale, SwiftMultiplatformRuntime.MultiPreviews.PreviewScreenSizes, SwiftMultiplatformRuntime.MultiPreviews.PreviewDynamicColors, SwiftMultiplatformRuntime.MultiPreviews.PreviewPlatforms] as [[SwiftMultiplatformRuntime.PreviewSettings]]).flatMap { $0 }"), code)
    }

    func testAccessModifiersAndOtherAttributes() {
        XCTAssertTrue(peer("@Preview @Composable public func Card() {}").contains("public func __preview_Card()"))
        XCTAssertTrue(peer("@Preview @Composable private func Card() {}").contains("private func __preview_Card()"))
        XCTAssertTrue(peer("@available(iOS 26, *) @Preview @Composable func Card() {}").contains("@available(iOS 26, *) func __preview_Card()"))
        XCTAssertTrue(peer("@MainActor @Preview @Composable func Card() {}").contains("content: { MainActor.assumeIsolated { Card() } }"))
    }

    func testStaticMethod() {
        let code = peer("enum Screens {\n    @Preview @Composable static func Card() {}\n}")
        XCTAssertTrue(code.contains("static func __preview_Card()"), code)
    }

    func testProvider() {
        let code = peer("""
        @PreviewLightDark
        @Preview(name: "u", parameter: Users.self, limit: 3)
        @Composable func Card(user: User, big: Bool = false) {}
        """)
        XCTAssertTrue(code.contains("provider: Users.self, limit: 3, content: { Card(user: $0) })"), code)
        XCTAssertTrue(code.contains("PreviewSettings(name: \"u\")"), code)
        XCTAssertTrue(peer("@PreviewLightDark(parameter: Users.self) @Composable func Card(_ user: User) {}").contains("provider: Users.self, content: { Card($0) })"))
        XCTAssertTrue(peer("@Preview(parameter: Users.self) @MainActor @Composable func Card(for user: User) {}")
            .contains("content: { value in MainActor.assumeIsolated { Card(for: value) } }"))
    }

    func testDiagnostics() {
        error("@Preview struct Card {}", "only be put on a function")
        error("@Preview @PreviewLightDark let card = 1", "only be put on a function")
        error("@Preview func Card() {}", "Add @Composable")
        error("struct S {\n    @Preview @Composable func Card() {}\n}", "needs an instance")
        error("extension S {\n    @Preview @PreviewFontScale @Composable func Card() {}\n}", "Make 'Card' static")
        error("func outer() {\n    @Preview @Composable func Card() {}\n}", "local function")
        error("@Preview @Composable func Card(title: String) {}", "its parameter 'title' has no value")
        error("@PreviewLightDark @Composable func Card(title: String) {}", "@PreviewLightDark(parameter: YourProvider.self)")
        error("@Preview @Composable func Card() async {}", "async or throwing")
        error("@Preview @Composable func Card() throws {}", "async or throwing")
        error("@Preview @Composable func Card() -> Int { 1 }", "returns nothing")
        error("@Preview(parameter: P.self) @Composable func Card() {}", "exactly one parameter")
        error("@Preview(parameter: P.self) @Composable func Card(a: Int, b: Int) {}", "exactly one parameter")
        error("@Preview(parameter: P.self) @Composable func Card(a: inout Int) {}", "inout or variadic")
        error("@Preview(parameter: P.self) @Preview(parameter: Q.self) @Composable func Card(a: Int) {}", "different sample data")
    }
}
