/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if canImport(UIKit)
import UIKit
import SwiftUI

// androidx.compose.ui.tooling equivalents: Xcode Previews, a layout inspector dump and recomposition
// diagnostics.

// MARK: - Previews

/// Hosts composable content in SwiftUI, for Xcode Previews, with `LocalInspectionMode` true. For the settings of a function marked `@Preview`,
/// use `PreviewHost` inside it:
///
///     #Preview { ComposePreview { Greeting("Android") } }
///     #Preview("Dark", traits: .sizeThatFitsLayout) { ComposePreview(colorScheme: .dark) { Card() } }
public struct ComposePreview: UIViewRepresentable {
    let content: () -> Void
    let colorScheme: UIUserInterfaceStyle
    public init(colorScheme: UIUserInterfaceStyle = .unspecified, content: @escaping () -> Void) {
        self.content = content; self.colorScheme = colorScheme
    }
    public func makeUIView(context: Context) -> UIView {
        let content = self.content
        let v: UIView = ComposeView(frame: .zero) { CompositionLocalProvider(LocalInspectionMode.provides(true)) { content() } } ?? {
            let l = UILabel(); l.text = "Metal unavailable"; return l
        }()
        v.overrideUserInterfaceStyle = colorScheme
        return v
    }
    public func updateUIView(_ uiView: UIView, context: Context) {}
}

// MARK: - Inspector

extension ComposeView {
    /// Layout inspector snapshot as JSON: every layout node with its kind, bounds (points, in the view),
    /// modifier chain, layer state and semantics; plus recomposition counts when
    /// `Composer.tracer` is a `RecompositionCounter`. Write it to a file and diff, or feed it to a tool.
    public func inspectorJSON(prettyPrinted: Bool = true) -> String {
        func node(_ n: LayoutNode) -> [String: Any] {
            var d: [String: Any] = [
                "kind": Self.kindName(n),
                "bounds": [n.frame.minX, n.frame.minY, n.frame.width, n.frame.height].map { Double($0) },
            ]
            let mods = n.modifier.elements.map { Self.elementName($0) }
            if !mods.isEmpty { d["modifiers"] = mods }
            if let t = n.text?.string { d["text"] = t }
            if n.needsMeasure { d["needsMeasure"] = true }
            if let s = n.ownSemantics() {
                var sem: [String: Any] = [:]
                if let t = s.testTag { sem["testTag"] = t }
                if let c = s.contentDescription { sem["contentDescription"] = c }
                if !s.text.isEmpty { sem["text"] = s.text }
                if let r = s.role { sem["role"] = "\(r)" }
                if s.onClick != nil { sem["onClick"] = true }
                if s.scrollBy != nil { sem["scrollable"] = true }
                if !sem.isEmpty { d["semantics"] = sem }
            }
            let kids = n.children.map(node)
            if !kids.isEmpty { d["children"] = kids }
            return d
        }
        var root: [String: Any] = ["root": node(rootNode), "size": [Double(bounds.width), Double(bounds.height)],
                                   "renderedFrames": renderedFrameCount]
        if let counter = Composer.tracer as? RecompositionCounter {
            root["recompositions"] = counter.counts
        }
        let opts: JSONSerialization.WritingOptions = prettyPrinted ? [.prettyPrinted, .sortedKeys] : [.sortedKeys]
        return (try? JSONSerialization.data(withJSONObject: root, options: opts)).flatMap { String(data: $0, encoding: .utf8) } ?? "{}"
    }

    static func kindName(_ n: LayoutNode) -> String {
        let s = "\(n.kind)"
        return String(s.prefix { $0 != "(" })
    }
    static func elementName(_ e: Modifier.Element) -> String {
        if case .node(let a) = e { return a.inspect().name ?? "node" }
        let s = "\(e)"
        return String(s.prefix { $0 != "(" })
    }
}

// MARK: - Recomposition diagnostics

/// Live recomposition counts over a ComposeView (Android Studio's Layout Inspector recomposition column):
/// the composables that ran most since the last reset, refreshed every second. Installs a
/// `RecompositionCounter` as `Composer.tracer` (debug builds: the macro registers source names).
public final class RecompositionOverlay: UILabel {
    public let counter: RecompositionCounter
    private var timer: Timer?
    public var maxRows = 8

    @discardableResult
    public static func install(on view: UIView) -> RecompositionOverlay {
        let c = (Composer.tracer as? RecompositionCounter) ?? RecompositionCounter()
        Composer.tracer = c
        let o = RecompositionOverlay(counter: c)
        view.addSubview(o)
        o.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            o.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -8),
            o.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -8),
        ])
        return o
    }

    init(counter: RecompositionCounter) {
        self.counter = counter
        super.init(frame: .zero)
        numberOfLines = 0
        font = .monospacedSystemFont(ofSize: 10, weight: .regular)
        textColor = .white
        backgroundColor = UIColor.black.withAlphaComponent(0.7)
        layer.cornerRadius = 6
        clipsToBounds = true
        isUserInteractionEnabled = false
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in self?.refresh() }
        refresh()
    }
    required init?(coder: NSCoder) { fatalError() }
    deinit { timer?.invalidate() }

    func refresh() {
        let top = counter.counts.sorted { $0.value > $1.value }.prefix(maxRows)
        text = top.isEmpty ? " recompositions: – " : top.map { " \(String(format: "%5d", $0.value))  \($0.key) " }.joined(separator: "\n")
    }
}

/// Compose's recomposeHighlighter (from the Compose samples): a border that flashes each time this
/// element recomposes; it turns from blue to red and thickens as the count grows.
public extension Modifier {
    __consuming func recomposeHighlighter(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> Modifier {
        guard let c = Composer.current else { return self }
        let box = c.rememberImpl(siteKey(file, line, column), keys: []) { RecomposeCount() }
        box.count += 1
        let n = box.count
        let t = min(1, Float(n) / 20)
        let color = Color(t, 0.3 * (1 - t), 1 - t)
        return self.border(1 + CGFloat(t) * 4, color)
    }
}
final class RecomposeCount { var count = 0 }
#endif
