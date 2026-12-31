/*
 * Copyright 2020 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift. The root node isn't in a modifier: it knows the roots of the content and of the open popups.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

package protocol DragAndDropManager: AnyObject {
    /// True when the source itself has to notice that a drag begins; false when the system does (UIKit).
    var isRequestDragAndDropTransferRequired: Bool { get }
    func requestDragAndDropTransfer(_ node: DragAndDropNode, _ offset: CGPoint?)
    func registerTargetInterest(_ target: DragAndDropNode)
    func isInterestedTarget(_ target: DragAndDropNode) -> Bool
}
#endif
