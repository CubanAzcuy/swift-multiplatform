/*
 * Copyright 2026 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift: UIKit's views with the semantics tree of each ComposeView.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime

enum UiHierarchyHandler {
    static func export(_ test: ComposeUiTest, to url: URL) throws {
        try Data(dump(test).utf8).write(to: url)
    }

    static func dump(_ test: ComposeUiTest) -> String {
        var out = ""
        func line(_ s: String) { out += s + "\n" }
        func prefix(_ depth: Int) -> String { "+" + String(repeating: "-", count: depth) + ">" }
        let rule = String(repeating: "=", count: 52)
        guard let content = test.view else {
            line(rule); line("--- No UI hierarchy found ---"); line(rule)
            return out
        }
        var top: UIView = content
        while let parent = top.superview { top = parent }
        line(rule); line("--- View and Compose Hierarchy ---"); line(rule)
        func walk(_ view: UIView, _ depth: Int) {
            if depth > 0 { line("|") }
            line("\(prefix(depth))\(type(of: view)) frame=\(view.frame)\(view.isHidden ? " hidden" : "")")
            if view === content, let tree = try? test.onRoot().printToString() {
                line("|")
                let indent = String(repeating: " ", count: prefix(depth + 1).count)
                for (i, text) in tree.split(separator: "\n", omittingEmptySubsequences: false).enumerated() where !text.isEmpty {
                    line((i == 0 ? prefix(depth + 1) : indent) + text)
                }
            }
            view.subviews.forEach { walk($0, depth + 1) }
        }
        walk(top, 0)
        return out
    }
}
#endif
