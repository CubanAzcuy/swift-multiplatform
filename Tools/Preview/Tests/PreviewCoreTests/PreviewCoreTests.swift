import PreviewCore
import SwiftParser
import SwiftSyntax
import XCTest

final class ScannerTests: XCTestCase {
    func testFindsFunctionsAtFileScopeAndInTypes() {
        let found = PreviewScanner.scan("""
        import SwiftMultiplatform

        @Preview @Composable func A() {}
        @PreviewLightDark
        @Preview(name: "x")
        @Composable
        private func B() {}
        @Composable func notOne() {}
        enum Outer {
            struct Inner { @SwiftMultiplatform.Preview @Composable static func C() {} }
        }
        extension Outer.Inner { @PreviewFontScale @Composable private static func D() {} }
        """)
        XCTAssertEqual(found.map(\.name), ["A", "B", "C", "D"])
        XCTAssertEqual(found.map(\.types), [[], [], ["Outer", "Inner"], ["Outer.Inner"]])
        XCTAssertEqual(found.map(\.line), [3, 7, 10, 12])
    }

    func testIgnoresCommentsStringsAndLocalFunctions() {
        let found = PreviewScanner.scan("""
        // @Preview func no() {}
        let text = "@Preview func no() {}"
        func f() { @Preview func local() {} }
        """)
        XCTAssertEqual(found, [])
    }

    func testKeepsIfConditions() {
        let found = PreviewScanner.scan("""
        #if os(iOS)
        @Preview @Composable func A() {}
        #elseif os(tvOS)
        @Preview @Composable func B() {}
        #else
        @Preview @Composable func C() {}
        #endif
        """)
        XCTAssertEqual(found.map(\.conditions), [["(os(iOS))"], ["!(os(iOS)) && (os(tvOS))"], ["!(os(iOS)) && !(os(tvOS))"]])
    }

    func testKeepsAvailability() {
        let found = PreviewScanner.scan("""
        @available(iOS 18, *)
        struct S { @available(iOS 26, *) @Preview @Composable static func A() {} }
        """)
        XCTAssertEqual(found.first?.availability, ["iOS 18, *", "iOS 26, *"])
    }
}

final class EntryTests: XCTestCase {
    func testKeepsLineNumbersAndAddsTheEntry() {
        let source = "import SwiftMultiplatform\n@Preview @Composable private func A() {}"
        let entry = PreviewEntry.source(for: source, path: "/x/My \"file\".swift", functions: PreviewScanner.scan(source),
                                        symbol: "sm_entry_1", imports: ["Models"])
        let lines = entry.split(separator: "\n", omittingEmptySubsequences: false)
        XCTAssertEqual(lines[0], "#sourceLocation(file: \"/x/My \\\"file\\\".swift\", line: 1)")
        XCTAssertEqual(lines[1], "import SwiftMultiplatform")          // line 1 of the original
        XCTAssertEqual(lines[3], "#sourceLocation()")
        XCTAssertTrue(entry.contains("import Models\n"))
        XCTAssertTrue(entry.contains("list.append(__preview_A())"))
        XCTAssertTrue(entry.contains("@_cdecl(\"sm_entry_1\")"))
        XCTAssertFalse(Parser.parse(source: entry).hasError)
    }

    func testMembersConditionsAndAvailabilityParse() {
        let source = """
        #if DEBUG
        enum S {
            @available(iOS 18, *)
            @Preview @Composable private static func A() {}
        }
        #endif
        """
        let entry = PreviewEntry.source(for: source, path: "/x/F.swift", functions: PreviewScanner.scan(source), symbol: "e")
        XCTAssertTrue(entry.contains("extension S {"))
        XCTAssertTrue(entry.contains("if #available(iOS 18, *) { list.append(__preview_A()) }"))
        XCTAssertTrue(entry.contains("@available(iOS 18, *)\nextension S {"))       // the type may be newer than the target
        XCTAssertTrue(entry.contains("#if (DEBUG)\nif #available(iOS 18, *) { S.__sm_collect_0(&list) }\n#endif"))
        XCTAssertFalse(Parser.parse(source: entry).hasError)
    }
}

final class DiagnosticsTests: XCTestCase {
    let output = """
    /tmp/gen/Other.swift:2:1: warning: unused
    /x/Card.swift:12:14: error: cannot find 'Txt' in scope
    12 |         Txt("a")
       |         `- error: cannot find 'Txt' in scope
    /x/Card.swift:3:6: note: did you mean 'Text'?
    """

    func testReadsPlaces() {
        let d = Diagnostics.parse(output)
        XCTAssertEqual(d.map(\.line), [2, 12, 3])
        XCTAssertEqual(d[1], Diagnostic(file: "/x/Card.swift", line: 12, column: 14, severity: .error, message: "cannot find 'Txt' in scope"))
    }

    func testReportHasErrorsNotesAndAHint() {
        let report = Diagnostics.report(output, file: "/x/Card.swift")
        XCTAssertTrue(report.hasPrefix("/x/Card.swift:12:14: error: cannot find 'Txt' in scope\n/x/Card.swift:3:6: note:"))
        XCTAssertFalse(report.contains("warning"))
        XCTAssertTrue(report.contains("hint: only this file is compiled"))
    }

    func testMovesAnErrorOutOfAMacrosText() {
        let source = "import SwiftMultiplatform\n\n@Composable\nfunc Card() {\n    Text(\"a\")\n    Txt(\"b\")\n}\n"
        let expanded = "{\n    withCallSite(1) {\n            Txt(\"b\")\n    }\n}"
        let output = """
        /t/@__swiftmacro_4Card.swift:3:13: error: cannot find 'Txt' in scope
        /x/Card.swift:3:1: note: in expansion of macro 'Composable' on global function 'Card' here
        """
        let report = Diagnostics.report(output, file: "/x/Card.swift", source: source) { _ in expanded }
        XCTAssertTrue(report.hasPrefix("/x/Card.swift:6:5: error: cannot find 'Txt' in scope\nhint:"), report)
        // Without the macro's text the compiler's place stays.
        let kept = Diagnostics.report(output, file: "/x/Card.swift", source: source) { _ in nil }
        XCTAssertTrue(kept.hasPrefix("/t/@__swiftmacro_4Card.swift:3:13:"))
    }

    func testMovesToTheSecondOfTwoEqualLines() {
        let source = "\n\n@Composable\nfunc Card() {\n    Txt(\"b\")\n    Txt(\"b\")\n}\n"
        let expanded = "{\n    Txt(\"b\")\n    Txt(\"b\")\n}"
        let output = """
        /t/@__swiftmacro_4Card.swift:3:5: error: cannot find 'Txt' in scope
        /x/Card.swift:3:1: note: in expansion of macro 'Composable' on global function 'Card' here
        """
        let report = Diagnostics.report(output, file: "/x/Card.swift", source: source) { _ in expanded }
        XCTAssertTrue(report.hasPrefix("/x/Card.swift:6:5: error:"), report)
    }

    func testTheLongFormOfAvailabilityIsAskedForToo() {
        let source = "@available(iOS, introduced: 18)\n@Preview @Composable private func A() {}"
        let entry = PreviewEntry.source(for: source, path: "/x/F.swift", functions: PreviewScanner.scan(source), symbol: "e")
        XCTAssertTrue(entry.contains("if #available(iOS 18, *) { list.append(__preview_A()) }"), entry)
        XCTAssertFalse(Parser.parse(source: entry).hasError)
    }

    func testDropsTheRepeatOfASyntaxError() {
        let output = """
        /x/Card.swift:2:1: error: expected ')' in expression list
        /t/@__swiftmacro_4Card.swift:8:9: error: expected ')' in expression list
        /x/Card.swift:1:1: note: in expansion of macro 'Composable' on global function 'Card' here
        """
        XCTAssertEqual(Diagnostics.report(output, file: "/x/Card.swift"), "/x/Card.swift:2:1: error: expected ')' in expression list")
    }

    func testLeavesOutWhatAFailedAttributeCauses() {
        let output = """
        /x/a.swift:4:35: error: argument 'showSystemUi' must precede argument 'device'
        /x/gen/a.swift:61:9: error: cannot find '__preview_A' in scope
        """
        XCTAssertEqual(Diagnostics.report(output, file: "/x/a.swift"), "/x/a.swift:4:35: error: argument 'showSystemUi' must precede argument 'device'")
    }

    func testOutputWithoutPlacesStaysWhole() {
        XCTAssertEqual(Diagnostics.report("error: no such SDK\n", file: "/x/a.swift"), "error: no such SDK")
    }
}

final class OptionsTests: XCTestCase {
    func testOnce() throws {
        let o = try Options.parse(["once", "a/Card.swift", "--out", "out", "--size", "320x480", "--import", "Models", "--link", "m.o"],
                                  environment: ["SM_PREVIEW_DEVICE": "d"], directory: "/w")
        XCTAssertEqual(o.file, "/w/a/Card.swift"); XCTAssertEqual(o.out, "/w/out"); XCTAssertEqual(o.device, "d")
        XCTAssertEqual(o.width, 320); XCTAssertEqual(o.height, 480); XCTAssertEqual(o.imports, ["Models"]); XCTAssertEqual(o.links, ["/w/m.o"])
    }

    func testRefusals() {
        for bad in [[], ["draw"], ["once", "a.swift"], ["watch"], ["stop", "a.swift"], ["watch", "a.swift", "--size", "3"],
                    ["watch", "a.swift", "--out"], ["watch", "a.swift", "b.swift"]] {
            XCTAssertThrowsError(try Options.parse(bad), bad.joined(separator: " "))
        }
    }
}
