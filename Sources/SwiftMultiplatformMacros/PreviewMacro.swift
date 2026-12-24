import SwiftSyntax
import SwiftSyntaxBuilder
import SwiftSyntaxMacros

/// `@Preview`, `@Previews` and the multi-preview attributes. A function may carry several, and Swift lets peer macros at file scope introduce
/// only names made from the declaration's, so the first of them writes one `__preview_<name>()` with the settings of all, and the others nothing.
///
/// ```swift
/// #if DEBUG
/// func __preview_Card() -> SwiftMultiplatformRuntime.PreviewDefinition {
///     SwiftMultiplatformRuntime.PreviewDefinition(function: "Card", file: "/path/Card.swift", line: 3,
///         previews: [SwiftMultiplatformRuntime.PreviewSettings(name: "Dark")], content: { Card() })
/// }
/// #endif
/// ```
public struct PreviewMacro: PeerMacro {
    static let multiPreviews: Set<String> = ["PreviewLightDark", "PreviewFontScale", "PreviewScreenSizes", "PreviewDynamicColors", "PreviewPlatforms"]

    static func name(_ attribute: AttributeSyntax) -> String {
        if let member = attribute.attributeName.as(MemberTypeSyntax.self) { return member.name.text }
        return attribute.attributeName.trimmedDescription
    }

    static func isPreview(_ attribute: AttributeSyntax) -> Bool {
        let n = name(attribute)
        return n == "Preview" || n == "Previews" || multiPreviews.contains(n)
    }

    public static func expansion(of node: AttributeSyntax, providingPeersOf declaration: some DeclSyntaxProtocol,
                                 in context: some MacroExpansionContext) throws -> [DeclSyntax] {
        let all = declaration.asProtocol(WithAttributesSyntax.self)?.attributes.compactMap { $0.as(AttributeSyntax.self) }.filter(isPreview) ?? []
        if let first = all.first, !isSame(first, node, context) { return [] }
        let attributes = all.isEmpty ? [node] : all
        let me = "@\(name(node))"

        guard let fn = declaration.as(FunctionDeclSyntax.self) else {
            throw MacroError("\(me) can only be put on a function. Move it to a @Composable function that shows what you want to see")
        }
        let functionName = fn.name.text
        let modifiers = fn.modifiers.map(\.name.text)
        let isStatic = modifiers.contains("static") || modifiers.contains("class")
        for outer in context.lexicalContext {
            if outer.is(FunctionDeclSyntax.self) || outer.is(ClosureExprSyntax.self) || outer.is(AccessorDeclSyntax.self) || outer.is(InitializerDeclSyntax.self) {
                throw MacroError("\(me) can't be used on a local function. Move '\(functionName)' to file scope, or make it a static function of a type")
            }
            let isType = outer.is(StructDeclSyntax.self) || outer.is(ClassDeclSyntax.self) || outer.is(EnumDeclSyntax.self)
                || outer.is(ActorDeclSyntax.self) || outer.is(ExtensionDeclSyntax.self) || outer.is(ProtocolDeclSyntax.self)
            if isType && !isStatic {
                throw MacroError("\(me) can't call a method that needs an instance. Make '\(functionName)' static, or move it to file scope")
            }
        }
        let fnAttributes = fn.attributes.compactMap { $0.as(AttributeSyntax.self) }
        if !fnAttributes.contains(where: { name($0) == "Composable" }) {
            throw MacroError("\(me) needs a @Composable function. Add @Composable to '\(functionName)'")
        }
        let effects = fn.signature.effectSpecifiers
        if effects?.asyncSpecifier != nil || effects?.throwsClause != nil {
            throw MacroError("\(me) can't call an async or throwing function. Remove 'async' and 'throws' from '\(functionName)'")
        }
        if let result = fn.signature.returnClause?.type.trimmedDescription, result != "Void", result != "()" {
            throw MacroError("\(me) needs a function that returns nothing. Call '\(functionName)' from a preview function that shows its result")
        }

        // The settings of every attribute, and the one provider they may name.
        var lists: [String] = [], singles: [String] = []
        var provider: String?, limit: String?
        func closeSingles() {
            if !singles.isEmpty { lists.append("[\(singles.joined(separator: ", "))]"); singles = [] }
        }
        for attribute in attributes {
            var arguments: LabeledExprListSyntax = []
            if case .argumentList(let list)? = attribute.arguments { arguments = list }
            var settings: [String] = []
            var theirProvider: String?, theirLimit: String?
            for argument in arguments {
                let value = argument.expression.trimmedDescription
                switch argument.label?.text {
                case "parameter": if !argument.expression.is(NilLiteralExprSyntax.self) { theirProvider = value }
                case "limit": theirLimit = value
                case let label?: settings.append("\(label): \(value)")
                case nil: settings.append(value)
                }
            }
            if let theirProvider {
                if let provider, provider != theirProvider || limit != theirLimit {
                    throw MacroError("The preview attributes of '\(functionName)' name different sample data. Give 'parameter:' and 'limit:' on one of them only")
                }
                provider = theirProvider; limit = theirLimit
            }
            switch name(attribute) {
            case "Preview":
                singles.append("SwiftMultiplatformRuntime.PreviewSettings(\(settings.joined(separator: ", ")))")
            case "Previews":
                closeSingles(); lists.append(settings.first ?? "[]")
            case let multi:
                closeSingles(); lists.append("SwiftMultiplatformRuntime.MultiPreviews.\(multi)")
            }
        }
        closeSingles()
        // `as` keeps the type checker from trying every overload of `+` over a long list.
        let previews = lists.count == 1 ? lists[0] : "([\(lists.joined(separator: ", "))] as [[SwiftMultiplatformRuntime.PreviewSettings]]).flatMap { $0 }"

        // The call. Without a provider nothing can be passed, so every parameter needs a default.
        let parameters = Array(fn.signature.parameterClause.parameters)
        let required = parameters.filter { $0.defaultValue == nil }
        // The call, given what to pass to the parameter.
        let call: (String) -> String
        if provider == nil {
            if let p = required.first {
                let parameter = (p.secondName ?? p.firstName).text
                throw MacroError("\(me) can't call '\(functionName)': its parameter '\(parameter)' has no value. Give it a default, or pass sample data with \(me)(parameter: YourProvider.self)")
            }
            call = { _ in "\(functionName)()" }
        } else {
            guard let p = required.count == 1 ? required.first : (required.isEmpty && parameters.count == 1 ? parameters.first : nil) else {
                throw MacroError("The sample data of 'parameter:' is passed to one parameter. '\(functionName)' needs exactly one parameter without a default")
            }
            if p.type.trimmedDescription.hasPrefix("inout ") || p.ellipsis != nil {
                throw MacroError("The sample data of 'parameter:' can't be passed to an inout or variadic parameter. Change the parameter of '\(functionName)'")
            }
            let label = p.firstName.text
            call = { value in label == "_" ? "\(functionName)(\(value))" : "\(functionName)(\(label): \(value))" }
        }
        // Previews are drawn on the main thread.
        let onMain = fnAttributes.contains { name($0) == "MainActor" }
        let content: String
        if onMain {
            content = provider == nil ? "{ MainActor.assumeIsolated { \(call("")) } }" : "{ value in MainActor.assumeIsolated { \(call("value")) } }"
        } else {
            content = "{ \(call("$0")) }"
        }

        let location = context.location(of: fn.name, at: .afterLeadingTrivia, filePathMode: .filePath)
        let file = location?.file.trimmedDescription ?? "\"\""
        let line = location?.line.trimmedDescription ?? "0"
        var arguments = ["function: \"\(functionName.filter { $0 != "`" })\"", "file: \(file)", "line: \(line)", "previews: \(previews)"]
        if let provider {
            arguments.append("provider: \(provider)")
            if let limit { arguments.append("limit: \(limit)") }
        }
        arguments.append("content: \(content)")

        var prefix = fnAttributes.filter { name($0) == "available" }.map { $0.trimmedDescription + "\n" }.joined()
        for modifier in modifiers where ["public", "package", "internal", "fileprivate", "private", "static"].contains(modifier) { prefix += modifier + " " }
        if modifiers.contains("class") { prefix += "static " }
        let source = """
        #if DEBUG
        \(prefix)func __preview_\(functionName.filter { $0 != "`" })() -> SwiftMultiplatformRuntime.PreviewDefinition {
        SwiftMultiplatformRuntime.PreviewDefinition(\(arguments.joined(separator: ", ")))
        }
        #endif
        """
        return [DeclSyntax("\(raw: source)")]
    }

    /// Whether `node` is the attribute `first`, which the compiler may hand over as a copy.
    private static func isSame(_ first: AttributeSyntax, _ node: AttributeSyntax, _ context: some MacroExpansionContext) -> Bool {
        guard first.trimmedDescription == node.trimmedDescription else { return false }
        func place(_ a: AttributeSyntax) -> String? {
            context.location(of: a).map { "\($0.line.trimmedDescription):\($0.column.trimmedDescription)" }
        }
        guard let a = place(first), let b = place(node) else { return true }
        return a == b
    }
}
