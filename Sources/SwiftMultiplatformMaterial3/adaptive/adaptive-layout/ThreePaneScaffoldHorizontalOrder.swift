/*
 * Copyright 2023 The Android Open Source Project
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
#if canImport(UIKit) || os(Android) || os(Linux)
import SwiftMultiplatform
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif

public struct ThreePaneScaffoldHorizontalOrder: PaneScaffoldHorizontalOrder, Equatable {
    let firstPane, secondPane, thirdPane: ThreePaneScaffoldRole
    init(_ firstPane: ThreePaneScaffoldRole, _ secondPane: ThreePaneScaffoldRole, _ thirdPane: ThreePaneScaffoldRole) {
        precondition(firstPane != secondPane && secondPane != thirdPane && firstPane != thirdPane,
                     "invalid ThreePaneScaffoldHorizontalOrder(\(firstPane), \(secondPane), \(thirdPane)) - panes must be unique")
        self.firstPane = firstPane; self.secondPane = secondPane; self.thirdPane = thirdPane
    }
    public var size: Int { 3 }
    public subscript(index: Int) -> ThreePaneScaffoldRole {
        precondition((0..<3).contains(index), "Invalid pane index \(index)")
        return index == 0 ? firstPane : index == 1 ? secondPane : thirdPane
    }
    public func indexOf(_ role: ThreePaneScaffoldRole) -> Int { role == firstPane ? 0 : role == secondPane ? 1 : 2 }

    func toLtrOrder(_ layoutDirection: LayoutDirection) -> ThreePaneScaffoldHorizontalOrder {
        layoutDirection == .rtl ? ThreePaneScaffoldHorizontalOrder(thirdPane, secondPane, firstPane) : self
    }
}
#endif
