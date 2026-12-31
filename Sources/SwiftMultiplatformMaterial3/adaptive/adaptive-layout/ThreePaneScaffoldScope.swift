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
// Modified for SwiftMultiplatform: translated to Swift. The scopes are classes; Compose's scope modifiers are plain Modifier extensions.
#if canImport(UIKit) || os(Android) || os(Linux)
import SwiftMultiplatform
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
import SwiftMultiplatformRuntime

/// What a pane scaffold's slots and drag handle can ask for.
public class ThreePaneScaffoldScope {
    let shared: ThreePaneScaffoldScopeShared
    public var focusRequesters: [ThreePaneScaffoldRole: FocusRequester] { shared.focusRequesters }
    public var saveableStateHolder: SaveableStateHolder { shared.saveableStateHolder }
    public var scaffoldStateTransition: Transition<ThreePaneScaffoldValue> { shared.transition! }
    public var motionDataProvider: ThreePaneScaffoldMotionDataProvider { shared.motionDataProvider }
    /// 1 at rest, else how far the scaffold is from its current to its target value.
    public var motionProgress: Float {
        guard let s = shared.state, s.currentState != s.targetState else { return 1 }
        return s.progressFraction
    }
    init(_ shared: ThreePaneScaffoldScopeShared) { self.shared = shared }
}

/// The scope of one pane's slot.
public final class ThreePaneScaffoldPaneScope: ThreePaneScaffoldScope {
    public let paneRole: ThreePaneScaffoldRole
    private let motionState = mutableStateOf(PaneMotion.ExitToLeft)
    private let interactableState = mutableStateOf(false)
    public var paneMotion: PaneMotion {
        get { motionState.value }
        set { if motionState.untrackedValue != newValue { motionState.value = newValue } }
    }
    public var isInteractable: Bool {
        get { interactableState.value }
        set { if interactableState.untrackedValue != newValue { interactableState.value = newValue } }
    }
    init(_ paneRole: ThreePaneScaffoldRole, _ shared: ThreePaneScaffoldScopeShared) { self.paneRole = paneRole; super.init(shared) }
}

final class ThreePaneScaffoldScopeShared {
    var state: (any ThreePaneScaffoldState)?
    var transition: Transition<ThreePaneScaffoldValue>?
    let motionDataProvider = ThreePaneScaffoldMotionDataProvider()
    var saveableStateHolder = SaveableStateHolder()
    let focusRequesters: [ThreePaneScaffoldRole: FocusRequester] = [.Primary: FocusRequester(), .Secondary: FocusRequester(), .Tertiary: FocusRequester()]
}

func rememberThreePaneScaffoldPaneScope(_ paneRole: ThreePaneScaffoldRole, _ scaffoldScope: ThreePaneScaffoldScope,
                                        _ paneMotion: PaneMotion, _ isInteractable: Bool) -> ThreePaneScaffoldPaneScope {
    let scope = remember(ObjectIdentifier(scaffoldScope.shared), paneRole) { ThreePaneScaffoldPaneScope(paneRole, scaffoldScope.shared) }
    scope.paneMotion = paneMotion
    scope.isInteractable = isInteractable
    return scope
}
#endif
