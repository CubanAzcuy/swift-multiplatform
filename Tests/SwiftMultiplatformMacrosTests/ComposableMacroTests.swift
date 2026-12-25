import SwiftParser
import SwiftSyntax
import SwiftSyntaxMacroExpansion
import XCTest
@testable import SwiftMultiplatformMacros

final class ComposableMacroTests: XCTestCase {
    private func expand(_ source: String) throws -> String {
        let file = Parser.parse(source: source)
        let fn = try XCTUnwrap(file.statements.first?.item.as(FunctionDeclSyntax.self))
        let attr = try XCTUnwrap(fn.attributes.first?.as(AttributeSyntax.self))
        let items = try ComposableMacro.expansion(of: attr, providingBodyFor: fn, in: BasicMacroExpansionContext())
        return items.map(\.trimmedDescription).joined(separator: "\n")
    }

    func testExpandsToRestartGroupWithMemoizedLambdas() throws {
        let out = try expand("""
        @Composable
        func Card(title: String, count: Int, onTap: @escaping () -> Void) {
            Text(title)
        }
        """)
        XCTAssertTrue(out.contains("SwiftMultiplatformRuntime.restartable("))
        XCTAssertTrue(out.contains("[title, count, __mc_onTap.token]"), out)
        XCTAssertTrue(out.contains("__mc_c.rememberLambda("))
        XCTAssertTrue(out.contains("let onTap: () -> Void = { [__mc_v = __mc_onTap.version] in SwiftMultiplatformRuntime.invokeComposableLambda("), out)
        XCTAssertTrue(out.contains("Text(title)"))
    }

    /// An optional in the `[Any]` input list needs an explicit `as Any`, or every caller gets a warning.
    func testOptionalParametersAreCoercedExplicitly() throws {
        let out = try expand("""
        @Composable
        func Row(title: String, value: String?, tick: Optional<Int>) { Text(title) }
        """)
        XCTAssertTrue(out.contains("[title, value as Any, tick as Any]"), out)
    }

    func testClosureWithArgumentsIsForwarded() throws {
        let out = try expand("""
        @Composable
        func Field(value: String, onChange: @escaping (String) -> Void) { }
        """)
        XCTAssertTrue(out.contains("let onChange: (String) -> Void = { [__mc_v = __mc_onChange.version] a0 in __mc_onChange.noteInvocation(__mc_v); return __mc_onChange.fn(a0) }"), out)
    }

    func testValueReturningComposableGetsReplaceableGroup() throws {
        let out = try expand("""
        @Composable
        func Presenter(count: Int) -> String { return "\\(count)" }
        """)
        XCTAssertTrue(out.contains("__mc_c.startReplaceGroup("))
        XCTAssertTrue(out.contains("defer { __mc_c.endGroup() }"))
        XCTAssertFalse(out.contains("restartable("))
    }

    func testNonEscapingContentLambdaBecomesInline() throws {
        let out = try expand("""
        @Composable
        func Section(title: String, content: () -> Void) {
            Text(title)
            content()
        }
        """)
        XCTAssertTrue(out.contains("__mc_c.startReplaceGroup("))
        XCTAssertFalse(out.contains("restartable("))
        XCTAssertTrue(out.contains("content()"))
    }

    func testEachStatementGetsItsOwnCallSite() throws {
        let out = try expand("""
        @Composable
        func Screen(show: Bool) {
            let count = remember { mutableStateOf(0) }
            Text("a")
            if show {
                Text("b")
            }
            Column {
                Text("c")
                Text("d")
            }
        }
        """)
        let sites = out.components(separatedBy: "withCallSite(").dropFirst().map { $0.prefix(while: { $0.isNumber }) }
        XCTAssertGreaterThanOrEqual(sites.count, 6, out)            // remember, a, b, Column, c, d
        XCTAssertEqual(Set(sites).count, sites.count, "every statement has a distinct site")
        XCTAssertTrue(out.contains("let count = SwiftMultiplatformRuntime.withCallSite("), "declarations keep their scope")
    }

    func testStatementsThatCannotMoveIntoAClosureAreLeftAlone() throws {
        let out = try expand("""
        @Composable
        func Items(values: [Int]) {
            for v in values {
                if v < 0 { continue }
                Text("\\(v)")
            }
            Box(Modifier.graphicsLayer { $0.alpha = 0.5 })
        }
        """)
        XCTAssertTrue(out.contains("if v < 0 { continue }") || out.contains("if v < 0 {\n continue"), out)
        XCTAssertFalse(out.contains("{\nif v < 0"), "a statement with continue is not wrapped: \(out)")
        XCTAssertTrue(out.contains("$0.alpha = 0.5"), out)
        XCTAssertFalse(out.contains("withCallSite(") && out.contains("{\n$0.alpha"), "the $0 statement is not wrapped")
    }

    /// Substring checks can't catch invalid output: re-parse every expansion (author's regression test).
    func testExpansionParsesWithoutErrors() throws {
        let out = try expand("""
        @Composable
        func Screen(items: [Int]) {
            LazyColumn { scope in
                scope.items(items) { id in
                    Text("\\(id)"); Spacer()
                }
            }
            let x = remember { 1 }; Text("\\(x)")
        }
        """)
        XCTAssertFalse(out.contains("inSwiftMultiplatformRuntime"), out)
        let reparsed = Parser.parse(source: "func __check() {\n" + out + "\n}")
        XCTAssertFalse(reparsed.hasError, out)
    }

    func testUnwrappableStatementsAreSaltedInPlace() throws {
        let out = try expand("""
        @Composable
        func Screen(items: [Int], load: () async -> Void) {
            guard !items.isEmpty else { return }
            for i in items { if i > 3 { break }; Text("\\(i)") }
            items.forEach {
                Text("\\($0)")
                Text("again")
            }
            @Remembered var count = 0
            Text("\\(count)")
        }
        """)
        XCTAssertTrue(out.contains("CallSite.enter("), out)
        XCTAssertTrue(out.contains("defer {\n SwiftMultiplatformRuntime.CallSite.leave(") || out.contains("CallSite.leave("), out)
        XCTAssertTrue(out.contains("@Remembered var count = 0"), "wrapper decls are salted, not rewritten: \(out)")
        XCTAssertTrue(out.contains("Text(\"\\($0)\")"), "$0 statements stay in their closure: \(out)")
        XCTAssertFalse(out.contains("{\nText(\"\\($0)\")"), "no wrapper opens right before a $0 statement: \(out)")
        let reparsed = Parser.parse(source: "func __check() {\n" + out + "\n}")
        XCTAssertFalse(reparsed.hasError, out)
    }

    func testEachTurnOfALoopIsMarked() throws {
        let out = try expand("""
        @Composable
        func Screen(items: [Int]) {
            outer: for i in items { for j in items { if j > i { continue outer }; Text("\\(j)") } }
            while more() { Text("a") }
            repeat { Text("b") } while more()
            for _ in items {}
        }
        """)
        XCTAssertEqual(out.components(separatedBy: "CallSite.enterTurn(&").count - 1, 4, out)
        XCTAssertEqual(out.components(separatedBy: "CallSite.leaveTurn(").count - 1, 4, out)
        let counters = out.components(separatedBy: "var __mc_n").dropFirst().map { $0.prefix(while: { $0.isNumber }) }
        XCTAssertEqual(Set(counters).count, counters.count, "each loop has its own counter")
        XCTAssertFalse(Parser.parse(source: "func __check() {\n" + out + "\n}").hasError, out)
    }

    func testLoneStatementsKeepImplicitReturns() throws {
        let out = try expand("""
        @Composable
        func Values(items: [Int]) -> [Int] {
            items.map { $0 * 2 }
        }
        """)
        XCTAssertTrue(out.contains("$0 * 2"), out)
        XCTAssertFalse(out.contains("{ let __mc_cs"), "a single-expression closure is not split: \(out)")
        XCTAssertFalse(Parser.parse(source: "func __check() -> [Int] {\n" + out + "\n}").hasError, out)
    }

    func testLiveLiteralsRewriteArgumentsOnly() throws {
        let out = try expand("""
        @Composable @LiveLiterals
        func Title() {
            Text("Hello", size: 17)
            let fixed = 3
        }
        """)
        XCTAssertTrue(out.contains("liveLiteral(\""), out)
        XCTAssertTrue(out.contains(", \"Hello\")"), out)
        XCTAssertTrue(out.contains(", 17)"), out)
        XCTAssertFalse(out.contains("liveLiteral(\"") && out.contains("withCallSite(SwiftMultiplatformRuntime.liveLiteral"),
                       "the macro's own call-site numbers are not rewritten: \(out)")
        XCTAssertTrue(out.contains("let fixed = SwiftMultiplatformRuntime.withCallSite("), out)
        XCTAssertFalse(Parser.parse(source: "func __check() {\n" + out + "\n}").hasError, out)
    }

    func testReadOnlyComposableHasNoGroup() throws {
        let out = try expand("""
        @Composable @ReadOnlyComposable
        func currentTint() -> Color { LocalTint.current }
        """)
        XCTAssertFalse(out.contains("startGroup("), out)
        XCTAssertFalse(out.contains("restartable("), out)
        XCTAssertTrue(out.contains("return"), out)
        XCTAssertTrue(out.contains("kind: .readOnly"), out)
    }

    func testNonRestartableComposableGetsReplaceableGroup() throws {
        let out = try expand("""
        @Composable @NonRestartableComposable
        func Wrapper(title: String) { Text(title) }
        """)
        XCTAssertTrue(out.contains("__mc_c.startReplaceGroup("), out)
        XCTAssertFalse(out.contains("restartable("), out)
    }

    func testNonSkippableComposableIsAlwaysChanged() throws {
        let out = try expand("""
        @Composable @NonSkippableComposable
        func Clock(title: String) { Text(title) }
        """)
        XCTAssertTrue(out.contains("[title, SwiftMultiplatformRuntime.NonSkippableParameter()]"), out)
    }

    func testTryStatementsGetTheirOwnCallSite() throws {
        let out = try expand("""
        @Composable
        func Loader(url: String) {
            do {
                let data = try load(url)
                Text(data)
            } catch {
                Text("failed")
            }
        }
        """)
        XCTAssertTrue(out.contains("try SwiftMultiplatformRuntime.withCallSite("), out)
        let reparsed = Parser.parse(source: "func __check() {\n" + out + "\n}")
        XCTAssertFalse(reparsed.hasError, out)
    }

    func testReportRegistrationIsEmitted() throws {
        let out = try expand("""
        @Composable
        func Card(title: String, onTap: @escaping () -> Void) { Text(title) }
        """)
        XCTAssertTrue(out.contains("ComposeCompilerReports.register("), out)
        XCTAssertTrue(out.contains("params: [\"title\", \"onTap\"]"), out)
    }

    func testRejectsAsync() {
        XCTAssertThrowsError(try expand("""
        @Composable
        func Bad() async { }
        """))
    }
}
