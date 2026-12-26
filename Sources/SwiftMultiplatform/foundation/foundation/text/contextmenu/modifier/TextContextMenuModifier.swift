/*
 * Copyright 2024 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#if canImport(UIKit)
import UIKit
#endif
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

public extension Modifier {
    /// Adds items to the menu of the text fields and selection containers inside, after the system's own.
    __consuming func appendTextContextMenuComponents(_ builder: @escaping (TextContextMenuBuilderScope) -> Void) -> Modifier {
        then(TextContextMenuDataElement(builder: LambdaBox(builder), filter: nil))
    }
    /// Keeps only the items `filter` is true for, the system's own (`TextContextMenuKeys`) and others. Separators are not asked about.
    __consuming func filterTextContextMenuComponents(_ filter: @escaping (TextContextMenuComponent) -> Bool) -> Modifier {
        then(TextContextMenuDataElement(builder: nil, filter: LambdaBox(filter)))
    }
}

private struct TextContextMenuDataElement: ModifierNodeElement {
    let builder: LambdaBox<(TextContextMenuBuilderScope) -> Void>?
    let filter: LambdaBox<(TextContextMenuComponent) -> Bool>?
    // Two closures can't be compared; giving a node the new one costs nothing.
    static func == (a: Self, b: Self) -> Bool { false }
    func create() -> TextContextMenuDataNode { let n = TextContextMenuDataNode(); update(n); return n }
    func update(_ node: TextContextMenuDataNode) { node.builder = builder?.fn; node.filter = filter?.fn }
}
final class TextContextMenuDataNode: ModifierNode {
    var builder: ((TextContextMenuBuilderScope) -> Void)?
    var filter: ((TextContextMenuComponent) -> Bool)?
}

extension LayoutNode {
    /// The menu of the text in this node: `own` items first, then what the modifiers around it add, nearest first.
    func collectTextContextMenuData(own: [TextContextMenuKeys]) -> TextContextMenuData {
        textContextMenuData(own.map { TextContextMenuComponent(key: $0) })
    }
    func textContextMenuData(_ own: [TextContextMenuComponent]) -> TextContextMenuData {
        let scope = TextContextMenuBuilderScope()
        for c in own { scope.addComponent(c) }
        var node: LayoutNode? = self
        while let n = node {
            for case let m as TextContextMenuDataNode in n.allModifierNodes.reversed() {
                m.builder?(scope)
                if let f = m.filter { scope.addFilter(f) }
            }
            node = n.parent
        }
        return scope.build()
    }

    #if os(Android) || os(Linux)
    /// The same for Android's floating toolbar: `items` has a bit for each of the system's items (TextMenuItem).
    func textMenu(_ items: Int32) -> (items: Int32, extra: [TextContextMenuItem]) {
        let all: [TextContextMenuKeys] = [.cut, .copy, .paste, .selectAll, .autofill]
        let c = collectTextContextMenuData(own: all.indices.filter { items & 1 << Int32($0) != 0 }.map { all[$0] }).components
        return (all.indices.reduce(0) { r, i in c.contains { $0.key == AnyHashable(all[i]) && !($0 is TextContextMenuItem) } ? r | 1 << Int32(i) : r }, c.compactMap { $0 as? TextContextMenuItem })
    }
    #elseif !os(tvOS)
    /// The same for UIKit's edit menu: `system` are UIKit's own items, `end` closes the menu.
    func editMenu(_ system: [(key: TextContextMenuKeys?, item: UIMenuElement)], end: @escaping () -> Void) -> [UIMenuElement] {
        let c = collectTextContextMenuData(own: system.compactMap(\.key)).components
        let own = system.filter { s in s.key == nil || c.contains { $0.key == AnyHashable(s.key!) && !($0 is TextContextMenuItem) } }.map(\.item)
        // A separator starts a group of its own.
        var groups: [[UIMenuElement]] = [[]]
        for x in c {
            if x === TextContextMenuSeparator.shared { groups.append([]) }
            else if let x = x as? TextContextMenuItem { groups[groups.count - 1].append(UIAction(title: x.label) { _ in x.onClick(EditMenuSession(end: end)) }) }
        }
        return own + groups[0] + groups.dropFirst().filter { !$0.isEmpty }.map { UIMenu(options: .displayInline, children: $0) }
    }
    #endif
}
#if canImport(UIKit)
private struct EditMenuSession: TextContextMenuSession { let end: () -> Void; func close() { end() } }
#endif
#endif
