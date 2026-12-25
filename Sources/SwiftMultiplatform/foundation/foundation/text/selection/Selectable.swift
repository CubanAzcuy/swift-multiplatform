/*
 * Copyright 2021 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift. PinnableContainer is the lazy list's own pin (lazyPin); the layout node stands for LayoutCoordinates.isAttached.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Provides a selectable: a text that takes part in the selection of its container.
protocol Selectable: AnyObject {
    var selectableId: Int64 { get }
    var bringIntoViewRequester: BringIntoViewRequester { get }
    func appendSelectableInfoToBuilder(_ builder: SelectionLayoutBuilder, isLast: Bool)
    func getSelectAllSelection() -> Selection?
    /// The position of the handle of `selection` in this selectable, nil when the handle isn't here.
    func getHandlePosition(_ selection: Selection, isStartHandle: Bool) -> CGPoint?
    func getLayoutCoordinates() -> LayoutCoordinates?
    func textLayoutResult() -> TextLayoutResult?
    func getText() -> AnnotatedString
    func getBoundingBox(_ offset: Int) -> CGRect
    func getLineLeft(_ offset: Int) -> CGFloat
    func getLineRight(_ offset: Int) -> CGFloat
    func getCenterYForOffset(_ offset: Int) -> CGFloat
    func getRangeOfLineContaining(_ offset: Int) -> TextRange
    func getLastVisibleOffset() -> Int
    func getLineHeight(_ offset: Int) -> CGFloat
    /// Keeps the text composed when it leaves a lazy list; returns what releases it, nil when there is nothing to pin.
    func pin() -> (() -> Void)?
    /// The part that shows as selected, nil for none.
    func highlight(_ range: TextRange?)
}
#endif
