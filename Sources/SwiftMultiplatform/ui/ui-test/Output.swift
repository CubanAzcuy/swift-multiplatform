/*
 * Copyright 2019 The Android Open Source Project
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *      http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */
// Modified for SwiftMultiplatform: translated to Swift; bounds are points.
#if canImport(UIKit) || os(Android) || os(Linux)
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#else
import UIKit
#endif
import SwiftMultiplatformRuntime

public extension SemanticsNodeInteraction {
    /// The node and its subtree with every semantics property and action.
    func printToString(maxDepth: Int = .max) throws -> String {
        let n = try fetchSemanticsNode()
        return "Printing with useUnmergedTree = '\(selector.unmerged)'\n" + printNode(n, maxDepth: maxDepth)
    }
    @discardableResult
    func printToLog(_ tag: String, maxDepth: Int = .max) throws -> Self {
        logTest(tag, "printToLog:\n" + (try printToString(maxDepth: maxDepth)))
        return self
    }
}

public extension SemanticsNodeInteractionCollection {
    func printToString(maxDepth: Int = 0) throws -> String {
        let nodes = try fetchSemanticsNodes()
        let body = nodes.isEmpty ? "There were 0 nodes found!" : nodes.enumerated().map { i, n in
            (nodes.count > 1 ? "\(i + 1)) " : "") + printNode(n, maxDepth: maxDepth)
        }.joined(separator: "\n")
        return "Printing with useUnmergedTree = '\(selector.unmerged)'\n" + body
    }
    @discardableResult
    func printToLog(_ tag: String, maxDepth: Int = 0) throws -> Self {
        logTest(tag, "printToLog:\n" + (try printToString(maxDepth: maxDepth)))
        return self
    }
}

#if canImport(UIKit)
func logTest(_ tag: String, _ message: String) { print("\(tag): \(message)") }
#endif

/// A node as error messages show it.
func describe(_ n: TestSemanticsNode) -> String { printNode(n, maxDepth: 0) }

private func printNode(_ n: TestSemanticsNode, maxDepth: Int) -> String {
    var out = ""
    func inner(_ n: TestSemanticsNode, _ level: Int, _ nestingIndent: String, _ followed: Bool) {
        let indent = level == 0 ? "" : followed ? "\(nestingIndent) | " : "\(nestingIndent)   "
        if level > 0 { out += "\(nestingIndent) |-" }
        let origin = n.node.positionInWindow, size = n.node.size
        out += "Node #\(n.node.id) at (l=\(number(origin.x)), t=\(number(origin.y)), r=\(number(origin.x + size.width)), b=\(number(origin.y + size.height)))pt"
        if let tag = n.config.testTag { out += ", Tag: '\(tag)'" }
        appendConfig(n.config, indent, &out)
        if level == maxDepth {
            let children = n.children.count, siblings = n.siblings.count
            if children > 0 || (siblings > 0 && level == 0) {
                var parts: [String] = []
                if children > 0 { parts.append(children > 1 ? "\(children) children" : "1 child") }
                if siblings > 0, level == 0 { parts.append(siblings > 1 ? "\(siblings) siblings" : "1 sibling") }
                out += "\n\(indent)Has " + parts.joined(separator: ", ")
            }
            return
        }
        for (i, child) in n.children.enumerated() {
            out += "\n"
            inner(child, level + 1, indent, i < n.children.count - 1)
        }
    }
    inner(n, 0, "", false)
    return out
}

private func number(_ v: CGFloat) -> String {
    let rounded = (v * 10).rounded() / 10
    return "\(Double(rounded))"
}

private func appendConfig(_ config: SemanticsConfiguration, _ indent: String, _ out: inout String) {
    var actions: [String] = [], units: [String] = []
    for (key, value) in config.sorted(by: { $0.key.name < $1.key.name }) {
        if key === SemanticsProperties.TestTag { continue }
        if value is any AnyAccessibilityAction || String(describing: type(of: value)).contains("->") { actions.append(key.name); continue }
        if type(of: value) == Void.self { units.append(key.name); continue }
        out += "\n\(indent)\(key.name) = '\(printValue(value))'"
    }
    if !units.isEmpty { out += "\n\(indent)[\(units.joined(separator: ", "))]" }
    if !actions.isEmpty { out += "\n\(indent)Actions = [\(actions.joined(separator: ", "))]" }
    if config.isMergingSemanticsOfDescendants { out += "\n\(indent)MergeDescendants = 'true'" }
    if config.isClearingSemantics { out += "\n\(indent)ClearAndSetSemantics = 'true'" }
}

private func printValue(_ value: Any) -> String {
    switch value {
    case let s as AnnotatedString: return s.spanStyles.isEmpty && s.paragraphStyles.isEmpty && s.stringAnnotations.isEmpty ? s.text : "\(s)"
    case let list as [Any]: return "[" + list.map(printValue).joined(separator: ", ") + "]"
    case let axis as ScrollAxisRange: return "ScrollAxisRange(value=\(axis.value()), maxValue=\(axis.maxValue()), reverseScrolling=\(axis.reverseScrolling))"
    case let custom as CustomAccessibilityAction: return custom.label
    default: return "\(value)"
    }
}
#endif
