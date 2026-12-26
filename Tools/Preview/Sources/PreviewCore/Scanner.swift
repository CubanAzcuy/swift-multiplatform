import SwiftParser
import SwiftSyntax

/// A function marked with a preview attribute, as the source says it.
public struct PreviewFunction: Equatable {
    public var name: String
    /// The types around a static preview function, outermost first: `["Outer", "Inner"]`. Empty at file scope.
    public var types: [String]
    /// The `#if` conditions around it, outermost first: the entry repeats them, so that it names only what gets compiled.
    public var conditions: [String]
    /// The arguments of each `@available` on the function or its types.
    public var availability: [String]
    public var line: Int

    public init(name: String, types: [String] = [], conditions: [String] = [], availability: [String] = [], line: Int) {
        self.name = name; self.types = types; self.conditions = conditions; self.availability = availability; self.line = line
    }
}

public enum PreviewScanner {
    static let attributeNames: Set<String> = ["Preview", "Previews", "PreviewLightDark", "PreviewFontScale", "PreviewScreenSizes",
                                              "PreviewDynamicColors", "PreviewPlatforms"]

    /// The preview functions of a source file, in the order written. A file with syntax errors gives what can be read; the compiler reports the rest.
    public static func scan(_ source: String) -> [PreviewFunction] {
        let tree = Parser.parse(source: source)
        let visitor = Visitor(converter: SourceLocationConverter(fileName: "", tree: tree))
        visitor.walk(tree)
        return visitor.found
    }

    private final class Visitor: SyntaxVisitor {
        var found: [PreviewFunction] = []
        private var types: [String] = []
        private var conditions: [String] = []
        private var availability: [String] = []
        private let converter: SourceLocationConverter

        init(converter: SourceLocationConverter) {
            self.converter = converter
            super.init(viewMode: .sourceAccurate)
        }

        private static func name(_ a: AttributeSyntax) -> String {
            a.attributeName.as(MemberTypeSyntax.self)?.name.text ?? a.attributeName.trimmedDescription
        }

        private static func available(_ list: AttributeListSyntax) -> [String] {
            list.compactMap { $0.as(AttributeSyntax.self) }.filter { name($0) == "available" }
                .compactMap { $0.arguments?.trimmedDescription }
        }

        override func visit(_ node: FunctionDeclSyntax) -> SyntaxVisitorContinueKind {
            let attributes = node.attributes.flatMap(Self.attributes)
            if attributes.contains(where: { PreviewScanner.attributeNames.contains(Self.name($0)) }) {
                // With its preview attributes only under `#if`, the macro writes nothing where the condition is false.
                let plain = node.attributes.compactMap { $0.as(AttributeSyntax.self) }.contains { PreviewScanner.attributeNames.contains(Self.name($0)) }
                let own = plain ? [] : node.attributes.compactMap { $0.as(IfConfigDeclSyntax.self) }.compactMap(Self.condition)
                found.append(PreviewFunction(name: node.name.text, types: types, conditions: conditions + own,
                                             availability: availability + Self.available(node.attributes),
                                             line: converter.location(for: node.name.positionAfterSkippingLeadingTrivia).line))
            }
            return .skipChildren      // the macro refuses local functions
        }

        /// When the block's preview attributes are there: the conditions of the clauses that have one.
        private static func condition(_ block: IfConfigDeclSyntax) -> String? {
            var earlier: [String] = [], with: [String] = []
            for clause in block.clauses {
                var parts = earlier.map { "!(\($0))" }
                if let c = clause.condition?.trimmedDescription { parts.append("(\(c))"); earlier.append(c) }
                guard case .attributes(let list)? = clause.elements,
                      list.flatMap(attributes).contains(where: { PreviewScanner.attributeNames.contains(name($0)) }) else { continue }
                with.append(parts.joined(separator: " && "))
            }
            return with.isEmpty ? nil : with.map { "(\($0))" }.joined(separator: " || ")
        }

        /// The attributes of one element of an attribute list, those inside `#if` included.
        private static func attributes(_ element: AttributeListSyntax.Element) -> [AttributeSyntax] {
            if let a = element.as(AttributeSyntax.self) { return [a] }
            guard let block = element.as(IfConfigDeclSyntax.self) else { return [] }
            return block.clauses.flatMap { clause -> [AttributeSyntax] in
                if case .attributes(let list)? = clause.elements { return list.flatMap(attributes) }
                return []
            }
        }

        override func visit(_ node: IfConfigDeclSyntax) -> SyntaxVisitorContinueKind {
            var earlier: [String] = []
            for clause in node.clauses {
                var parts = earlier.map { "!(\($0))" }
                if let c = clause.condition?.trimmedDescription { parts.append("(\(c))"); earlier.append(c) }
                conditions.append(parts.joined(separator: " && "))
                if let elements = clause.elements { walk(elements) }
                conditions.removeLast()
            }
            return .skipChildren
        }

        private func enter(_ name: String, _ list: AttributeListSyntax, _ members: MemberBlockSyntax) -> SyntaxVisitorContinueKind {
            let saved = availability
            types.append(name); availability += Self.available(list)
            walk(members)
            types.removeLast(); availability = saved
            return .skipChildren
        }

        override func visit(_ n: StructDeclSyntax) -> SyntaxVisitorContinueKind { enter(n.name.text, n.attributes, n.memberBlock) }
        override func visit(_ n: ClassDeclSyntax) -> SyntaxVisitorContinueKind { enter(n.name.text, n.attributes, n.memberBlock) }
        override func visit(_ n: EnumDeclSyntax) -> SyntaxVisitorContinueKind { enter(n.name.text, n.attributes, n.memberBlock) }
        override func visit(_ n: ActorDeclSyntax) -> SyntaxVisitorContinueKind { enter(n.name.text, n.attributes, n.memberBlock) }
        override func visit(_ n: ExtensionDeclSyntax) -> SyntaxVisitorContinueKind {
            enter(n.extendedType.trimmedDescription, n.attributes, n.memberBlock)
        }
    }
}
