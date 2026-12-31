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
#if canImport(UIKit) || os(Android) || os(Linux)
import SwiftMultiplatform
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
import SwiftMultiplatformRuntime

/// A list and its detail: side by side where the window is wide enough, one at a time where it isn't.
public func ListDetailPaneScaffold(directive: PaneScaffoldDirective, value: ThreePaneScaffoldValue,
                                   listPane: @escaping (ThreePaneScaffoldPaneScope) -> Void,
                                   detailPane: @escaping (ThreePaneScaffoldPaneScope) -> Void,
                                   modifier: Modifier = .empty,
                                   extraPane: ((ThreePaneScaffoldPaneScope) -> Void)? = nil,
                                   paneExpansionDragHandle: ((ThreePaneScaffoldScope, PaneExpansionState) -> Void)? = nil,
                                   paneExpansionState: PaneExpansionState? = nil,
                                   file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    // Closures by what they captured (SameFunction): bare, they never compare equal, and every resize frame would run the whole scaffold.
    restartable(siteKey(file, line, column), [directive, value, modifier, SameFunction(listPane), SameFunction(detailPane), SameFunction(extraPane), SameFunction(paneExpansionDragHandle), paneExpansionState as Any]) {
        ThreePaneScaffold(modifier: modifier.fillMaxSize(), scaffoldDirective: directive, scaffoldValue: value,
                          paneOrder: ListDetailPaneScaffoldDefaults.PaneOrder, secondaryPane: listPane, tertiaryPane: extraPane,
                          paneExpansionState: paneExpansionState, paneExpansionDragHandle: paneExpansionDragHandle, primaryPane: detailPane,
                          file: file, line: line, column: column)
    }
}

/// The same, driven by a `ThreePaneScaffoldState` (for a navigator).
public func ListDetailPaneScaffold(directive: PaneScaffoldDirective, scaffoldState: any ThreePaneScaffoldState,
                                   listPane: @escaping (ThreePaneScaffoldPaneScope) -> Void,
                                   detailPane: @escaping (ThreePaneScaffoldPaneScope) -> Void,
                                   modifier: Modifier = .empty,
                                   extraPane: ((ThreePaneScaffoldPaneScope) -> Void)? = nil,
                                   paneExpansionDragHandle: ((ThreePaneScaffoldScope, PaneExpansionState) -> Void)? = nil,
                                   paneExpansionState: PaneExpansionState? = nil,
                                   file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    // Closures by what they captured (SameFunction): bare, they never compare equal, and every resize frame would run the whole scaffold.
    restartable(siteKey(file, line, column), [directive, ObjectIdentifier(scaffoldState), modifier, SameFunction(listPane), SameFunction(detailPane), SameFunction(extraPane), SameFunction(paneExpansionDragHandle), paneExpansionState as Any]) {
        ThreePaneScaffold(modifier: modifier.fillMaxSize(), scaffoldDirective: directive, scaffoldState: scaffoldState,
                          paneOrder: ListDetailPaneScaffoldDefaults.PaneOrder, secondaryPane: listPane, tertiaryPane: extraPane,
                          paneExpansionState: paneExpansionState, paneExpansionDragHandle: paneExpansionDragHandle, primaryPane: detailPane,
                          file: file, line: line, column: column)
    }
}

public enum ListDetailPaneScaffoldDefaults {
    public static func adaptStrategies(detailPaneAdaptStrategy: AdaptStrategy = .Hide, listPaneAdaptStrategy: AdaptStrategy = .Hide,
                                       extraPaneAdaptStrategy: AdaptStrategy = .Hide) -> ThreePaneScaffoldAdaptStrategies {
        ThreePaneScaffoldAdaptStrategies(primaryPaneAdaptStrategy: detailPaneAdaptStrategy, secondaryPaneAdaptStrategy: listPaneAdaptStrategy,
                                         tertiaryPaneAdaptStrategy: extraPaneAdaptStrategy)
    }
    static let PaneOrder = ThreePaneScaffoldHorizontalOrder(.Secondary, .Primary, .Tertiary)
}

public enum ListDetailPaneScaffoldRole {
    public static let List = ThreePaneScaffoldRole.Secondary
    public static let Detail = ThreePaneScaffoldRole.Primary
    public static let Extra = ThreePaneScaffoldRole.Tertiary
}
#endif
