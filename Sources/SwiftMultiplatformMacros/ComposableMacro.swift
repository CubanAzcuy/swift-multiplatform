import Foundation
import SwiftCompilerPlugin
import SwiftSyntax
import SwiftSyntaxBuilder
import SwiftSyntaxMacros

/// `@Composable` — the Swift stand-in for the Kotlin Compose compiler plugin.
///
/// Input:
/// ```swift
/// @Composable
/// func Card(title: String, count: Int, onTap: @escaping () -> Void) {
///     Text("\(title) \(count)")
///     Button("Tap", onClick: onTap)
/// }
/// ```
/// Expansion (what the Kotlin plugin emits as startRestartGroup / $changed / skipToGroupEnd /
/// updateScope, plus strong-skipping lambda memoization):
/// ```swift
/// let __mc_c = SwiftMultiplatformRuntime.Composer.current!
/// let __mc_onTap = __mc_c.rememberLambda(<key> &+ 3, onTap)       // caller-side, stable identity
/// SwiftMultiplatformRuntime.restartable(<key>, [title, count, __mc_onTap]) {
///     let onTap: () -> Void = { __mc_onTap.fn() }                   // always the latest closure
///     Text("\(title) \(count)")
///     Button("Tap", onClick: onTap)
/// }
/// ```
/// The group key is a hash of the function's name, signature and file, fixed at compile time.
/// Call-site identity for siblings comes from positional matching (and `key(...)` for loops),
/// exactly as in Compose.
public struct ComposableMacro: BodyMacro {
    public static func expansion(
        of node: AttributeSyntax,
        providingBodyFor declaration: some DeclSyntaxProtocol & WithOptionalCodeBlockSyntax,
        in context: some MacroExpansionContext
    ) throws -> [CodeBlockItemSyntax] {
        guard let fn = declaration.as(FunctionDeclSyntax.self) else {
            throw MacroError("@Composable can only be applied to functions")
        }
        guard let body = fn.body else {
            throw MacroError("@Composable functions need a body")
        }
        if fn.signature.effectSpecifiers?.asyncSpecifier != nil || fn.signature.effectSpecifiers?.throwsClause != nil {
            throw MacroError("@Composable functions cannot be async or throwing")
        }

        let loc = context.location(of: fn)
        let fileText = loc?.file.trimmedDescription ?? ""
        // The type it stands in too: `A.Content()` and `B.Content()` of one file are two groups.
        let owners = context.lexicalContext.map { $0.as(StructDeclSyntax.self)?.name.text ?? $0.as(ClassDeclSyntax.self)?.name.text
            ?? $0.as(EnumDeclSyntax.self)?.name.text ?? $0.as(ExtensionDeclSyntax.self)?.extendedType.trimmedDescription ?? "" }.joined(separator: ".")
        // As an expression: the macro runs on the computer that builds, and the key has to fit an Int of the one that runs (32 bits in WebAssembly, which keeps the low half).
        let key = "Int(truncatingIfNeeded: \(stableKey("\(fileText)|\(owners)|\(fn.name.text)|\(fn.genericWhereClause?.trimmedDescription ?? "")|\(fn.signature.trimmedDescription)")) as Int64)"
        let fileName = fileText.trimmingCharacters(in: CharacterSet(charactersIn: "\"")).split(separator: "/").last.map(String.init) ?? "?"
        let location = "\(fileName):\(loc?.line.trimmedDescription ?? "?")"
        let attributeNames = Set(fn.attributes.compactMap { $0.as(AttributeSyntax.self)?.attributeName.trimmedDescription })
        let readOnly = attributeNames.contains("ReadOnlyComposable") || attributeNames.contains("ExplicitGroupsComposable")
        let nonRestartable = attributeNames.contains("NonRestartableComposable")
        let paramNames = fn.signature.parameterClause.parameters.compactMap { p -> String? in
            let n = (p.secondName ?? p.firstName).text
            if n == "_" { return nil }
            if let a = p.type.as(AttributedTypeSyntax.self), a.specifiers.contains(where: { $0.trimmedDescription == "inout" }) { return nil }
            return n
        }
        func registration(_ kind: String) -> String {
            let names = paramNames.map { "\"\($0)\"" }.joined(separator: ", ")
            return "if SwiftMultiplatformRuntime.ComposeCompilerReports.isEnabled || SwiftMultiplatformRuntime.Composer.isTraceInProgress { "
                + "SwiftMultiplatformRuntime.ComposeCompilerReports.register(\(key), \"\(fn.name.text)\", \"\(location)\", kind: .\(kind), params: [\(names)]) }"
        }

        // Value-returning composables (presenters, `rememberX` helpers) are not restartable or
        // skippable in Compose either: they get a replaceable group so their slots stay positional.
        // The same goes for functions taking a non-escaping content lambda (`content: () -> Void`):
        // it can't be stored for recomposition, so the function is inline-like (state read in it
        // recomposes the caller, as with Compose's inline Row/Column content).
        let hasInlineLambda = fn.signature.parameterClause.parameters.contains { p in
            closureType(p.type) != nil && !isEscaping(p.type)
        }
        let returnsValue = fn.signature.returnClause.map { r -> Bool in
            let t = r.type.trimmedDescription
            return t != "Void" && t != "()"
        } ?? false
        var rewrittenBody = CallSiteRewriter().visit(body.statements)
        if attributeNames.contains("LiveLiterals") {
            rewrittenBody = LiveLiteralRewriter(prefix: location).visit(rewrittenBody)
        }
        var statements = rewrittenBody.trimmedDescription
        // A single-expression body relies on implicit return; the expansion adds statements before it.
        // A lone `if` or `switch` is a value too, unless its branches return by themselves.
        if returnsValue, body.statements.count == 1 {
            var isValue = false
            switch body.statements.first!.item {
            case .expr: isValue = true
            case .stmt(let s) where s.is(ExpressionStmtSyntax.self):
                let scanner = StatementScanner(viewMode: .sourceAccurate)
                scanner.walk(s)
                isValue = !scanner.unsafe
            default: break
            }
            if isValue { statements = "return " + statements }
        }
        if readOnly {
            // No group at all: the body only reads composition state.
            let source = registration("readOnly") + "\n" + statements
            let items: CodeBlockItemListSyntax = "\(raw: source)"
            return Array(items)
        }
        if returnsValue || hasInlineLambda || nonRestartable {
            let kind = hasInlineLambda ? "inline" : "replaceable"
            let source = """
            \(registration(kind))
            let __mc_c = SwiftMultiplatformRuntime.Composer.current!
            __mc_c.startReplaceGroup(\(key))
            defer { __mc_c.endGroup() }
            \(statements)
            """
            let items: CodeBlockItemListSyntax = "\(raw: source)"
            return Array(items)
        }

        var preamble: [String] = []
        var params: [String] = []
        var shadows: [String] = []

        // What a method belongs to is an input as its parameters are (Compose compares receivers).
        if let around = context.lexicalContext.first, around.asProtocol(DeclGroupSyntax.self) != nil,
           !fn.modifiers.contains(where: { $0.name.text == "static" || $0.name.text == "class" }) {
            params.append("self as Any")
        }

        for (index, p) in fn.signature.parameterClause.parameters.enumerated() {
            let name = (p.secondName ?? p.firstName).text
            if name == "_" { continue }
            if let attributed = p.type.as(AttributedTypeSyntax.self),
               attributed.specifiers.contains(where: { $0.trimmedDescription == "inout" }) {
                continue   // inout values are not comparable inputs
            }
            if let fnType = closureType(p.type) {
                let box = "__mc_\(name)"
                let arity = fnType.parameters.count
                let args = (0..<arity).map { "a\($0)" }.joined(separator: ", ")
                let typeText = fnType.trimmedDescription
                let closure: String
                if arity == 0 && (typeText == "() -> Void" || typeText == "() -> ()") {
                    // Composable content gets its own restart group (Compose's ComposableLambda).
                    closure = "{ [__mc_v = \(box).version] in SwiftMultiplatformRuntime.invokeComposableLambda(\(key) &+ \(1000 + index), \(box), version: __mc_v) }"
                } else {
                    let call = "\(box).noteInvocation(__mc_v); return \(box).fn(\(args))"
                    closure = "{ [__mc_v = \(box).version] \(args) in \(call) }"
                }
                preamble.append("let \(box) = __mc_c.rememberLambda(\(key) &+ \(index + 1), \(name))")
                params.append("\(box).token")
                shadows.append("let \(name): \(typeText) = \(closure)")
            } else {
                // Explicit `as Any`: an optional in an [Any] literal warns otherwise.
                let isOptional = p.type.is(OptionalTypeSyntax.self) || p.type.trimmedDescription.hasPrefix("Optional<")
                params.append(isOptional ? "\(name) as Any" : name)
            }
        }

        if attributeNames.contains("NonSkippableComposable") {
            params.append("SwiftMultiplatformRuntime.NonSkippableParameter()")
        }

        if !preamble.isEmpty {
            preamble.insert("let __mc_c = SwiftMultiplatformRuntime.Composer.current!", at: 0)
        }
        preamble.insert(registration("restartable"), at: 0)
        let paramList = params.joined(separator: ", ")
        let inner = (shadows + [statements]).joined(separator: "\n")
        let source = preamble.map { $0 + "\n" }.joined()
            + "SwiftMultiplatformRuntime.restartable(\(key), [\(paramList)]) {\n\(inner)\n}"
        let items: CodeBlockItemListSyntax = "\(raw: source)"
        return Array(items)
    }

    private static func isEscaping(_ type: TypeSyntax) -> Bool {
        guard let attributed = type.as(AttributedTypeSyntax.self) else { return false }
        return attributed.attributes.contains { $0.trimmedDescription.hasPrefix("@escaping") }
    }

    /// Plain (non-async, non-throwing) function types, optionally behind @escaping/@Sendable.
    private static func closureType(_ type: TypeSyntax) -> FunctionTypeSyntax? {
        var t = type
        if let attributed = t.as(AttributedTypeSyntax.self) { t = attributed.baseType }
        guard let fnType = t.as(FunctionTypeSyntax.self) else { return nil }
        if fnType.effectSpecifiers?.asyncSpecifier != nil || fnType.effectSpecifiers?.throwsClause != nil { return nil }
        return fnType
    }

    /// FNV-1a, cut to 60 bits so that it is a positive Int64 literal. Where `Int` has 32 bits the key is its low half, which may be negative.
    private static func stableKey(_ s: String) -> Int {
        var h: UInt64 = 0xcbf2_9ce4_8422_2325
        for b in s.utf8 {
            h ^= UInt64(b)
            h = h &* 0x100_0000_01b3
        }
        return Int(truncatingIfNeeded: h & 0x0FFF_FFFF_FFFF_FFFF)
    }
}

/// Gives each statement of a @Composable body (and of closures/blocks nested in it) its own call site.
///
/// Inside a macro expansion every `#line`/`#column` default argument resolves to the attached function,
/// so without this all calls in a body share one group key. Most statements are wrapped in
/// `withCallSite(<source position>) { ... }`. Statements that can't move into a closure (`return`,
/// `break`, `continue` inside them, `$0`, `await`, `guard`, loops, property-wrapper locals) are salted
/// in place instead:
///
///     let __mc_cs<pos> = SwiftMultiplatformRuntime.CallSite.enter(<pos>)
///     defer { SwiftMultiplatformRuntime.CallSite.leave(__mc_cs<pos>) }
///     <statement>
///
/// The defer restores the salt on every exit path; statements after it chain from it, which is
/// deterministic because they are only reached through it. A lone statement that can't be wrapped keeps the
/// enclosing site (it may be an implicit return), as do bare `return`/`break`/`continue`/`fallthrough` and
/// `defer` (they make no calls).
final class CallSiteRewriter: SyntaxRewriter {
    override func visit(_ node: CodeBlockItemListSyntax) -> CodeBlockItemListSyntax {
        var items: [CodeBlockItemSyntax] = []
        let lone = node.count == 1
        for item in node {
            let site = item.positionAfterSkippingLeadingTrivia.utf8Offset &+ 1   // position in the original source
            let unsafe = StatementScanner.mustNotWrap(item)
            let rewritten = super.visit(item)
            var lead = item.leadingTrivia
            if lead.isEmpty { lead = .space }
            if StatementScanner.needsNoSite(item) {
                items.append(rewritten)
                continue
            }
            if let loop = StatementScanner.loop(in: item) {
                // Counts the turns; each turn starts with `enterTurn` (`turned`).
                items.append(CodeBlockItemSyntax("var \(raw: Self.turnName(loop)) = 0").with(\.leadingTrivia, lead).with(\.semicolon, .semicolonToken()))
                lead = .space
            }
            let controlFlow = StatementScanner.isControlFlow(item)
            let wrapperDecl = StatementScanner.isAttributedVariable(item)
            if unsafe || controlFlow || wrapperDecl {
                // Could be an implicit return. A loop cannot, and two branches that are each one loop need their own sites.
                if lone && StatementScanner.loop(in: item) == nil { items.append(rewritten.with(\.leadingTrivia, lead)); continue }
                let name = "__mc_cs\(site)"
                let prefix: CodeBlockItemListSyntax = """
                let \(raw: name) = SwiftMultiplatformRuntime.CallSite.enter(\(raw: site)); defer { SwiftMultiplatformRuntime.CallSite.leave(\(raw: name)) }
                """
                for (k, p) in prefix.enumerated() {
                    // Explicit `;`: the printed expansion keeps these on the statement's line.
                    items.append(p.with(\.leadingTrivia, k == 0 ? lead : .space)
                                  .with(\.semicolon, .semicolonToken()))
                }
                items.append(rewritten.with(\.leadingTrivia, .space))
                continue
            }
            // The wrapper is new syntax with no trivia: restore the statement's own leading trivia, or
            // `{ scope in` + statement would fuse into `inSwiftMultiplatformRuntime`. Statements sharing a line
            // keep their `;`, so a space is enough when there was no newline. (Fix from the author's build.)
            items.append(wrap(rewritten, site: site).with(\.leadingTrivia, lead))
        }
        return CodeBlockItemListSyntax(items)
    }

    private static func turnName(_ loop: Syntax) -> String { "__mc_n\(loop.positionAfterSkippingLeadingTrivia.utf8Offset &+ 1)" }
    /// A loop's body, with a mark of which turn it is: `for` without `key` keeps what each turn remembers and saves apart.
    private func turned(_ body: CodeBlockSyntax, _ loop: some SyntaxProtocol) -> CodeBlockSyntax {
        guard !body.statements.isEmpty else { return body }
        let count = Self.turnName(Syntax(loop)), name = count.replacingOccurrences(of: "__mc_n", with: "__mc_t")
        let mark: CodeBlockItemListSyntax = """
        let \(raw: name) = SwiftMultiplatformRuntime.CallSite.enterTurn(&\(raw: count)); defer { SwiftMultiplatformRuntime.CallSite.leaveTurn(\(raw: name)) }
        """
        var items = mark.map { $0.with(\.leadingTrivia, .space).with(\.semicolon, .semicolonToken()) }
        for (i, s) in body.statements.enumerated() { items.append(i == 0 && s.leadingTrivia.isEmpty ? s.with(\.leadingTrivia, .space) : s) }
        return body.with(\.statements, CodeBlockItemListSyntax(items))
    }
    override func visit(_ node: ForStmtSyntax) -> StmtSyntax {
        let v = super.visit(node).cast(ForStmtSyntax.self); return StmtSyntax(v.with(\.body, turned(v.body, node)))
    }
    override func visit(_ node: WhileStmtSyntax) -> StmtSyntax {
        let v = super.visit(node).cast(WhileStmtSyntax.self); return StmtSyntax(v.with(\.body, turned(v.body, node)))
    }
    override func visit(_ node: RepeatStmtSyntax) -> StmtSyntax {
        let v = super.visit(node).cast(RepeatStmtSyntax.self); return StmtSyntax(v.with(\.body, turned(v.body, node)))
    }

    private func wrapped(_ e: some SyntaxProtocol, _ site: Int) -> ExprSyntax {
        // A throwing `try` inside moves into the closure; withCallSite rethrows, so mark the call `try`.
        let needsTry = StatementScanner.containsThrowingTry(e)
        return ExprSyntax("\(raw: needsTry ? "try " : "")SwiftMultiplatformRuntime.withCallSite(\(raw: site)) {\n\(raw: e.trimmedDescription)\n}")
    }

    private func wrap(_ item: CodeBlockItemSyntax, site: Int) -> CodeBlockItemSyntax {
        switch item.item {
        case .expr(let e):
            return item.with(\.item, .expr(wrapped(e, site)))
        case .decl(let d):
            guard let v = d.as(VariableDeclSyntax.self) else { return item }
            var bindings: [PatternBindingSyntax] = []
            for b in v.bindings {
                if let initializer = b.initializer, !initializer.value.is(ClosureExprSyntax.self) {
                    bindings.append(b.with(\.initializer, initializer.with(\.value, wrapped(initializer.value, site))))
                } else {
                    bindings.append(b)
                }
            }
            let newDecl = v.with(\.bindings, PatternBindingListSyntax(bindings))
            return item.with(\.item, .decl(DeclSyntax(newDecl)))
        case .stmt(let st):
            if let r = st.as(ReturnStmtSyntax.self), let e = r.expression {
                return item.with(\.item, .stmt(StmtSyntax(r.with(\.expression, wrapped(e, site)))))
            }
            if let es = st.as(ExpressionStmtSyntax.self) {
                return item.with(\.item, .stmt(StmtSyntax(es.with(\.expression, wrapped(es.expression, site)))))
            }
            return item
        }
    }
}

/// `@LiveLiterals`: rewrites number, string and boolean literals passed as call arguments into
/// `SwiftMultiplatformRuntime.liveLiteral("<File.swift>:<pos>", literal)`, so `LiveLiterals.update` can change
/// them at run time (Compose's live literals). Literals inside `#` macros are left alone.
final class LiveLiteralRewriter: SyntaxRewriter {
    /// "File.swift:<line of the function>": positions inside a macro are relative to the function.
    let prefix: String
    init(prefix: String) { self.prefix = prefix; super.init(viewMode: .sourceAccurate) }

    override func visit(_ node: MacroExpansionExprSyntax) -> ExprSyntax { ExprSyntax(node) }

    override func visit(_ node: LabeledExprSyntax) -> LabeledExprSyntax {
        let visited = super.visit(node)
        let e = visited.expression
        guard e.is(IntegerLiteralExprSyntax.self) || e.is(FloatLiteralExprSyntax.self)
                || e.is(BooleanLiteralExprSyntax.self) || isPlainString(e),
              let call = node.parent?.parent?.as(FunctionCallExprSyntax.self),
              !call.calledExpression.trimmedDescription.hasPrefix("SwiftMultiplatformRuntime.") else { return visited }
        let key = "\(prefix)+\(node.expression.positionAfterSkippingLeadingTrivia.utf8Offset)"
        let replacement: ExprSyntax = "SwiftMultiplatformRuntime.liveLiteral(\(literal: key), \(raw: e.trimmedDescription))"
        return visited.with(\.expression, replacement.with(\.leadingTrivia, e.leadingTrivia).with(\.trailingTrivia, e.trailingTrivia))
    }

    private func isPlainString(_ e: ExprSyntax) -> Bool {
        guard let s = e.as(StringLiteralExprSyntax.self) else { return false }
        return s.segments.allSatisfy { $0.is(StringSegmentSyntax.self) }
    }
}

/// Finds constructs that can't move into a closure, without descending into nested closures
/// (a `return` or `$0` inside a nested closure belongs to that closure and is fine).
final class StatementScanner: SyntaxVisitor {
    private(set) var unsafe = false
    private(set) var throwingTry = false

    /// A plain `try` (not `try?`/`try!`) outside nested closures.
    static func containsThrowingTry(_ node: some SyntaxProtocol) -> Bool {
        let scanner = StatementScanner(viewMode: .sourceAccurate)
        scanner.walk(node)
        return scanner.throwingTry
    }

    /// Statements that make no calls, or whose position must not change: no site needed.
    static func needsNoSite(_ item: CodeBlockItemSyntax) -> Bool {
        switch item.item {
        case .stmt(let st):
            if let r = st.as(ReturnStmtSyntax.self) { return r.expression == nil }
            return st.is(BreakStmtSyntax.self) || st.is(ContinueStmtSyntax.self) || st.is(FallThroughStmtSyntax.self)
                || st.is(DeferStmtSyntax.self)
        case .decl(let d):
            return !d.is(VariableDeclSyntax.self)          // nested funcs, types, #if blocks
        case .expr:
            return false
        }
    }

    /// if/switch/loops/guard/do: salted in place (their blocks are rewritten statement by statement).
    static func isControlFlow(_ item: CodeBlockItemSyntax) -> Bool {
        func check(_ n: some SyntaxProtocol) -> Bool {
            n.is(IfExprSyntax.self) || n.is(SwitchExprSyntax.self) || n.is(ForStmtSyntax.self)
                || n.is(WhileStmtSyntax.self) || n.is(RepeatStmtSyntax.self) || n.is(GuardStmtSyntax.self)
                || n.is(DoStmtSyntax.self) || n.is(LabeledStmtSyntax.self)
        }
        switch item.item {
        case .expr(let e): return check(e)
        case .stmt(let st):
            if let es = st.as(ExpressionStmtSyntax.self) { return check(es.expression) }
            return check(st)
        case .decl: return false
        }
    }

    /// The loop that a statement is, if it is one.
    static func loop(in item: CodeBlockItemSyntax) -> Syntax? {
        guard case .stmt(var st) = item.item else { return nil }
        while let l = st.as(LabeledStmtSyntax.self) { st = l.statement }
        return st.is(ForStmtSyntax.self) || st.is(WhileStmtSyntax.self) || st.is(RepeatStmtSyntax.self) ? Syntax(st) : nil
    }

    /// `@Remembered var x = 0`: the wrapper's init runs outside any initializer closure.
    static func isAttributedVariable(_ item: CodeBlockItemSyntax) -> Bool {
        guard case .decl(let d) = item.item, let v = d.as(VariableDeclSyntax.self) else { return false }
        return !v.attributes.isEmpty
    }

    static func mustNotWrap(_ item: CodeBlockItemSyntax) -> Bool {
        if case .stmt(let st) = item.item, let r = st.as(ReturnStmtSyntax.self) {
            // `return expr` is wrapped on its expression; scan only that.
            guard let e = r.expression else { return true }
            let scanner = StatementScanner(viewMode: .sourceAccurate)
            scanner.walk(e)
            return scanner.unsafe
        }
        let scanner = StatementScanner(viewMode: .sourceAccurate)
        scanner.walk(item)
        return scanner.unsafe
    }

    override func visit(_ node: ClosureExprSyntax) -> SyntaxVisitorContinueKind { .skipChildren }
    override func visit(_ node: ReturnStmtSyntax) -> SyntaxVisitorContinueKind { unsafe = true; return .skipChildren }
    override func visit(_ node: BreakStmtSyntax) -> SyntaxVisitorContinueKind { unsafe = true; return .skipChildren }
    override func visit(_ node: ContinueStmtSyntax) -> SyntaxVisitorContinueKind { unsafe = true; return .skipChildren }
    override func visit(_ node: FallThroughStmtSyntax) -> SyntaxVisitorContinueKind { unsafe = true; return .skipChildren }
    // `try` can move into the rethrowing withCallSite closure (the wrapper gets `try` too).
    override func visit(_ node: TryExprSyntax) -> SyntaxVisitorContinueKind {
        if node.questionOrExclamationMark == nil { throwingTry = true }
        return .visitChildren
    }
    override func visit(_ node: AwaitExprSyntax) -> SyntaxVisitorContinueKind { unsafe = true; return .skipChildren }
    override func visit(_ node: DeclReferenceExprSyntax) -> SyntaxVisitorContinueKind {
        let t = node.baseName.text   // `$0` cannot move into a closure; a wrapper's `$name` can
        if t.hasPrefix("$"), t.dropFirst().allSatisfy(\.isNumber) { unsafe = true }
        return .skipChildren
    }
    // Control-flow statements are never wrapped themselves; their blocks are handled by the rewriter.
    override func visit(_ node: IfExprSyntax) -> SyntaxVisitorContinueKind { .skipChildren }
    override func visit(_ node: SwitchExprSyntax) -> SyntaxVisitorContinueKind { .skipChildren }
    override func visit(_ node: ForStmtSyntax) -> SyntaxVisitorContinueKind { unsafe = true; return .skipChildren }
    override func visit(_ node: WhileStmtSyntax) -> SyntaxVisitorContinueKind { unsafe = true; return .skipChildren }
    override func visit(_ node: RepeatStmtSyntax) -> SyntaxVisitorContinueKind { unsafe = true; return .skipChildren }
    override func visit(_ node: GuardStmtSyntax) -> SyntaxVisitorContinueKind { unsafe = true; return .skipChildren }
    override func visit(_ node: DoStmtSyntax) -> SyntaxVisitorContinueKind { unsafe = true; return .skipChildren }
    override func visit(_ node: DeferStmtSyntax) -> SyntaxVisitorContinueKind { unsafe = true; return .skipChildren }
}

struct MacroError: Error, CustomStringConvertible {
    let description: String
    init(_ d: String) { description = d }
}

/// `@ReadOnlyComposable`, `@NonRestartableComposable`, `@ExplicitGroupsComposable`, `@LiveLiterals`: markers read by
/// `@Composable` on the same function. They generate nothing themselves.
public struct ComposeMarkerMacro: PeerMacro {
    public static func expansion(of node: AttributeSyntax, providingPeersOf declaration: some DeclSyntaxProtocol,
                                 in context: some MacroExpansionContext) throws -> [DeclSyntax] {
        guard declaration.is(FunctionDeclSyntax.self) else {
            throw MacroError("\(node.attributeName.trimmedDescription) applies to @Composable functions")
        }
        return []
    }
}

/// `@Stable` / `@Immutable`: conform to ComposeStable, and structs/enums also to Equatable (synthesized,
/// so every stored property must be Equatable; the compiler says which one isn't).
public struct StabilityMacro: ExtensionMacro {
    public static func expansion(of node: AttributeSyntax, attachedTo declaration: some DeclGroupSyntax,
                                 providingExtensionsOf type: some TypeSyntaxProtocol, conformingTo protocols: [TypeSyntax],
                                 in context: some MacroExpansionContext) throws -> [ExtensionDeclSyntax] {
        let isValueType = declaration.is(StructDeclSyntax.self) || declaration.is(EnumDeclSyntax.self)
        var conformances: [String] = []
        for p in protocols {
            let name = p.trimmedDescription
            if name.hasSuffix("Equatable") && !isValueType { continue }
            conformances.append(name.hasSuffix("ComposeStable") ? "SwiftMultiplatformRuntime.ComposeStable" : name)
        }
        guard !conformances.isEmpty else { return [] }
        let ext: DeclSyntax = "extension \(type.trimmed): \(raw: conformances.joined(separator: ", ")) {}"
        return [ext.cast(ExtensionDeclSyntax.self)]
    }
}

@main
struct SwiftMultiplatformMacrosPlugin: CompilerPlugin {
    let providingMacros: [Macro.Type] = [ComposableMacro.self, ComposeMarkerMacro.self, StabilityMacro.self, PreviewMacro.self]
}
