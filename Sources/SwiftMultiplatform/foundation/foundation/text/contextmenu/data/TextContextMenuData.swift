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
// Modified for SwiftMultiplatform: translated to Swift. The item is here too, without an icon; the system's own menu shows them.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// What the menu over selected text shows, in order.
public struct TextContextMenuData: CustomStringConvertible {
    public let components: [TextContextMenuComponent]
    public init(components: [TextContextMenuComponent]) { self.components = components }
    public static let Empty = TextContextMenuData(components: [])
    public var description: String { "TextContextMenuData(components=[\n\t" + components.map { "\($0)" }.joined(separator: "\n\t") + "\n])" }
}

public class TextContextMenuComponent {
    public let key: AnyHashable
    init(key: AnyHashable) { self.key = key }
}
public final class TextContextMenuSeparator: TextContextMenuComponent {
    public static let shared = TextContextMenuSeparator()
    private init() { super.init(key: "separator") }
}
public final class TextContextMenuItem: TextContextMenuComponent, CustomStringConvertible {
    public let label: String
    /// An Android drawable resource (`R.drawable.…`) before the label in the dropdown menu; 0 for none.
    public let leadingIcon: Int
    public let onClick: (TextContextMenuSession) -> Void
    /// The same for a drawable of the system's theme (ContextMenuIcons), by the name `painterResource` takes.
    var iconName: String?
    /// A picture Kotlin handed over (what Android recognises in the selection).
    var iconImage: ImageBitmap?
    public init(key: AnyHashable, label: String, leadingIcon: Int = 0, onClick: @escaping (TextContextMenuSession) -> Void) {
        self.label = label; self.leadingIcon = leadingIcon; self.onClick = onClick; super.init(key: key)
    }
    public var description: String { "TextContextMenuItem(key=\(key), label=\"\(label)\", leadingIcon=\(leadingIcon))" }
}

/// Compose's ProcessTextKey: the key of another app's item (Android's ACTION_PROCESS_TEXT).
public struct ProcessTextKey: Hashable {
    public let id: Int
    init(_ id: Int) { self.id = id }
}

/// The key of what Android recognised in the selection (Compose's TextContextMenuTextClassificationItem).
struct TextClassificationKey: Hashable { let index: Int }

/// The menu that is open.
public protocol TextContextMenuSession { func close() }

/// The keys of the system's own items, for `filterTextContextMenuComponents`.
public enum TextContextMenuKeys: Hashable {
    case cut, copy, paste, selectAll, autofill
    public static let CutKey: AnyHashable = TextContextMenuKeys.cut
    public static let CopyKey: AnyHashable = TextContextMenuKeys.copy
    public static let PasteKey: AnyHashable = TextContextMenuKeys.paste
    public static let SelectAllKey: AnyHashable = TextContextMenuKeys.selectAll
    public static let AutofillKey: AnyHashable = TextContextMenuKeys.autofill
}
#endif
