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
// Modified for SwiftMultiplatform: translated to Swift; on every platform, so not named .android.
#if canImport(UIKit) || os(Android) || os(Linux)
import SwiftMultiplatform
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
import SwiftMultiplatformRuntime

public func NavigableListDetailPaneScaffold<T: Hashable>(
    navigator: ThreePaneScaffoldNavigator<T>,
    listPane: @escaping (ThreePaneScaffoldPaneScope) -> Void,
    detailPane: @escaping (ThreePaneScaffoldPaneScope) -> Void,
    modifier: Modifier = .empty,
    extraPane: ((ThreePaneScaffoldPaneScope) -> Void)? = nil,
    defaultBackBehavior: BackNavigationBehavior = .PopUntilScaffoldValueChange,
    paneExpansionDragHandle: ((ThreePaneScaffoldScope, PaneExpansionState) -> Void)? = nil,
    paneExpansionState: PaneExpansionState? = nil,
    file: StaticString = #fileID, line: UInt = #line, column: UInt = #column
) {
    // Closures by what they captured (SameFunction): bare, they never compare equal, and every resize frame would run the whole scaffold.
    restartable(siteKey(file, line, column), [ObjectIdentifier(navigator), SameFunction(listPane), SameFunction(detailPane), modifier, SameFunction(extraPane),
                                              defaultBackBehavior, SameFunction(paneExpansionDragHandle), paneExpansionState as Any]) {
        ThreePaneScaffoldPredictiveBackHandler(navigator: navigator, backBehavior: defaultBackBehavior)
        ListDetailPaneScaffold(directive: navigator.scaffoldDirective, scaffoldState: navigator.scaffoldState, listPane: listPane,
                               detailPane: detailPane, modifier: modifier, extraPane: extraPane,
                               paneExpansionDragHandle: paneExpansionDragHandle, paneExpansionState: paneExpansionState)
    }
}

public func NavigableSupportingPaneScaffold<T: Hashable>(
    navigator: ThreePaneScaffoldNavigator<T>,
    mainPane: @escaping (ThreePaneScaffoldPaneScope) -> Void,
    supportingPane: @escaping (ThreePaneScaffoldPaneScope) -> Void,
    modifier: Modifier = .empty,
    extraPane: ((ThreePaneScaffoldPaneScope) -> Void)? = nil,
    defaultBackBehavior: BackNavigationBehavior = .PopUntilScaffoldValueChange,
    paneExpansionDragHandle: ((ThreePaneScaffoldScope, PaneExpansionState) -> Void)? = nil,
    paneExpansionState: PaneExpansionState? = nil,
    file: StaticString = #fileID, line: UInt = #line, column: UInt = #column
) {
    // Closures by what they captured (SameFunction): bare, they never compare equal, and every resize frame would run the whole scaffold.
    restartable(siteKey(file, line, column), [ObjectIdentifier(navigator), SameFunction(mainPane), SameFunction(supportingPane), modifier, SameFunction(extraPane),
                                              defaultBackBehavior, SameFunction(paneExpansionDragHandle), paneExpansionState as Any]) {
        ThreePaneScaffoldPredictiveBackHandler(navigator: navigator, backBehavior: defaultBackBehavior)
        SupportingPaneScaffold(directive: navigator.scaffoldDirective, scaffoldState: navigator.scaffoldState, mainPane: mainPane,
                               supportingPane: supportingPane, modifier: modifier, extraPane: extraPane,
                               paneExpansionDragHandle: paneExpansionDragHandle, paneExpansionState: paneExpansionState)
    }
}
#endif
