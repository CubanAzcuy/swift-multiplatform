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
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Shows the menu of a text field or selection container. An app provides one to draw its own instead of the system's.
public protocol TextContextMenuProvider: AnyObject {
    /// Shows the menu and returns when it is closed; the task is cancelled when the text takes it away.
    @MainActor func showTextContextMenu(_ dataProvider: TextContextMenuDataProvider) async
}

/// The app's menu for a right click; nil for the system's.
public let LocalTextContextMenuDropdownProvider = compositionLocalOf { nil as TextContextMenuProvider? }
/// The app's toolbar over selected text; nil for the system's.
public let LocalTextContextMenuToolbarProvider = compositionLocalOf { nil as TextContextMenuProvider? }

public protocol TextContextMenuDataProvider: AnyObject {
    /// Where the menu points, in `destinationCoordinates`.
    func position(_ destinationCoordinates: LayoutCoordinates) -> CGPoint
    /// What the menu should keep free, in `destinationCoordinates`.
    func contentBounds(_ destinationCoordinates: LayoutCoordinates) -> CGRect
    func data() -> TextContextMenuData
}
#endif
