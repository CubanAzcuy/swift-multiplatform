import SwiftParser
import SwiftSyntax
import SwiftSyntaxMacroExpansion
import XCTest
@testable import SwiftMultiplatformMacros

/// The group key of a function is the same number whatever form the expansion writes it in.
final class ComposableKeyTests: XCTestCase {
    private let source = """
    @Composable func Plain() {}
    @Composable func Card(title: String, count: Int, onTap: @escaping () -> Void) { Text(title) }
    @Composable func Pick<T>(value: T) where T: Equatable {}
    struct A { @Composable func Content() {} }
    struct B { @Composable func Content() {} }
    extension List { @Composable func Row(at index: Int) {} }
    @Composable func Value(count: Int) -> String { return "" }
    @Composable func Section(content: () -> Void) { content() }
    """

    /// Every key the expansion registers, in source order: a literal, or `Int(truncatingIfNeeded: literal as Int64)`,
    /// whose value is worked out as the compiler would for the computer it compiles for.
    private func keys() throws -> [Int] {
        let file = Parser.parse(source: source)
        let context = BasicMacroExpansionContext(sourceFiles: [file: .init(moduleName: "App", fullFilePath: "/src/Keys.swift")])
        let out = file.expand(macros: ["Composable": ComposableMacro.self]) {
            BasicMacroExpansionContext(sharingWith: context, lexicalContext: $0.allMacroLexicalContexts())
        }.description
        let pattern = try NSRegularExpression(pattern: #"ComposeCompilerReports\.register\((?:Int\(truncatingIfNeeded: (\d+) as Int64\)|(\d+)),"#)
        return pattern.matches(in: out, range: NSRange(out.startIndex..., in: out)).map { match in
            let group = match.range(at: 1).location != NSNotFound ? 1 : 2
            return Int(truncatingIfNeeded: Int64(out[Range(match.range(at: group), in: out)!])!)
        }
    }

    func testKeysAreUnchanged() throws {
        // Taken from the macro as it was when it wrote plain literals.
        XCTAssertEqual(try keys(), [
            377_514_533_632_026_077, 595_191_968_524_843_148, 1_052_912_114_757_398_678, 828_981_210_032_894_311,
            710_147_309_525_127_754, 216_852_241_773_369_825, 202_206_821_413_286_370, 1_116_677_288_021_253_621,
        ])
    }
}
