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
// Modified for SwiftMultiplatform: translated to Swift. The bounds animation runs in the scaffold's measure pass instead of a lookahead modifier.
#if canImport(UIKit) || os(Android) || os(Linux)
import SwiftMultiplatform
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
import SwiftMultiplatformRuntime

private final class ScrimRef { var scrim: (() -> Void)? }

public extension ThreePaneScaffoldPaneScope {
    /// A pane's content with the default motions: it slides, fades or grows in and out, and glides to its new bounds.
    func AnimatedPane(modifier: Modifier = .empty, enterTransition: EnterTransition? = nil, exitTransition: ExitTransition? = nil,
                      boundsAnimationSpec: AnimationSpec = PaneMotionDefaults.AnimationSpec,
                      dragToResizeHandle: ((DragToResizeState) -> Void)? = nil,
                      file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                      content: @escaping (AnimatedPaneScope) -> Void) {
        let scope = self
        // Closures by what they captured (SameFunction): bare, they never compare equal, and every resize frame would run the whole pane.
        restartable(siteKey(file, line, column), [ObjectIdentifier(scope), modifier, enterTransition as Any, exitTransition as Any, boundsAnimationSpec, dragToResizeHandle.map { SameFunction($0) } as Any, SameFunction(content)]) {
            LocalAnimatedPaneOverride.current.AnimatedPane(AnimatedPaneOverrideScope(
                scope: scope, modifier: modifier,
                enterTransition: enterTransition ?? scope.motionDataProvider.calculateDefaultEnterTransition(scope.paneRole),
                exitTransition: exitTransition ?? scope.motionDataProvider.calculateDefaultExitTransition(scope.paneRole),
                boundsAnimationSpec: boundsAnimationSpec, dragToResizeHandle: dragToResizeHandle, content: content))
        }
    }
}

/// What an `AnimatedPane`'s content is in.
public typealias AnimatedPaneScope = AnimatedVisibilityScope

/// Replaces what `AnimatedPane` draws, for those below `LocalAnimatedPaneOverride`.
public protocol AnimatedPaneOverride {
    func AnimatedPane(_ scope: AnimatedPaneOverrideScope)
}

/// What an `AnimatedPaneOverride` is given.
public struct AnimatedPaneOverrideScope {
    public let scope: ThreePaneScaffoldPaneScope
    public let modifier: Modifier
    public let enterTransition: EnterTransition
    public let exitTransition: ExitTransition
    public let boundsAnimationSpec: AnimationSpec
    public let dragToResizeHandle: ((DragToResizeState) -> Void)?
    public let content: (AnimatedPaneScope) -> Void
}

public let LocalAnimatedPaneOverride = compositionLocalOf { DefaultAnimatedPaneOverride() as any AnimatedPaneOverride }

private struct DefaultAnimatedPaneOverride: AnimatedPaneOverride {
    func AnimatedPane(_ o: AnimatedPaneOverrideScope) {
        let scope = o.scope, modifier = o.modifier, boundsAnimationSpec = o.boundsAnimationSpec
        let dragToResizeHandle = o.dragToResizeHandle, content = o.content
        let role = scope.paneRole, paneMotion = scope.paneMotion
        let enter = o.enterTransition, exit = o.exitTransition
        let paneValue = scope.scaffoldStateTransition.targetState[role]
        let modifiers = modifier.splitPaneAndContentModifiers()
        let interactable = scope.isInteractable

        var m = Modifier.empty.then(AnimatedPaneElement(boundsAnimationSpec: boundsAnimationSpec))
            .focusRequester(scope.focusRequesters[role]!)
            .focusGroup()
        if interactable {
            m = m.semantics {
                $0.isTraversalGroup = true
                $0.paneTitle = paneTitle(role)
            }
        } else {
            // Nothing under a scrim or on its way out takes the focus or is read out.
            m = m.focusProperties { $0.canFocus = false; $0.onEnter = { $0.cancelFocusChange() } }.clearAndSetSemantics { _ in }
        }
        if paneValue.isLevitated { m = m.shadow(AnimatedPaneDefaults.ShadowElevation) }
        let drag = paneValue.dragToResizeState
        if let drag, dragToResizeHandle == nil { m = m.dragToResize(drag, showIndication: false) }
        if paneMotion != .AnimateBounds { m = m.clipToBounds() }
        m = m.then(modifiers.pane)

        scope.scaffoldStateTransition.AnimatedVisibility(visible: { $0[role] != .Hidden }, modifier: m, enter: enter, exit: exit) { visibility in
            scope.saveableStateHolder.SaveableStateProvider(role.rawValue) {       // a key that can be saved
                // Compose hands the pane's fixed size on to its content.
                Column(Modifier.empty.fillMaxSize().then(modifiers.content)) {
                    if let drag, let dragToResizeHandle {
                        Box(Modifier.empty.fillMaxWidth().wrapContentHeight().dragToResize(drag), contentAlignment: .center) {
                            dragToResizeHandle(drag)
                        }
                    }
                    content(visibility)
                }
            }
        }

        let ref = remember { ScrimRef() }
        if let s = paneValue.scrim { ref.scrim = s }
        if let scrim = ref.scrim {
            scope.scaffoldStateTransition.AnimatedVisibility(visible: { $0[role] != .Hidden }, enter: enter, exit: exit) { _ in scrim() }
        }
    }
}

enum AnimatedPaneDefaults {
    static let ShadowElevation: Dp = 15
}

private func paneTitle(_ role: ThreePaneScaffoldRole) -> String {
    switch role {
    case .primary: return composeString("m3_adaptive_default_pane_title_primary", "Primary pane")
    case .secondary: return composeString("m3_adaptive_default_pane_title_secondary", "Secondary pane")
    case .tertiary: return composeString("m3_adaptive_default_pane_title_tertiary", "Tertiary pane")
    }
}
#endif
