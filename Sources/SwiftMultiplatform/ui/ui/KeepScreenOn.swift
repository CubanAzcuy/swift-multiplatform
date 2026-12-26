/*
 * Copyright 2025 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift. On Apple it is the application's idle timer, shared by all windows; Linux has nothing to ask.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

public extension Modifier {
    /// The screen stays on while this element is in the composition.
    __consuming func keepScreenOn() -> Modifier { then(KeepScreenOnElement()) }
}

private struct KeepScreenOnElement: ModifierNodeElement {
    func create() -> KeepScreenOnNode { KeepScreenOnNode() }
    func update(_ node: KeepScreenOnNode) {}
}

private final class KeepScreenOnNode: ModifierNode {
    private weak var view: ComposeView?
    override func onAttach() { view = owner?.rootOwner as? ComposeView; view?.keepScreenOnCount += 1 }
    override func onDetach() { view?.keepScreenOnCount -= 1 }
}

#if canImport(UIKit)
@MainActor
enum KeepScreenOn {
    private static var count = 0
    static func add(_ n: Int) {
        let was = count > 0
        count += n
        if was != (count > 0) { UIApplication.shared.isIdleTimerDisabled = count > 0 }
    }
}
#endif
#endif
