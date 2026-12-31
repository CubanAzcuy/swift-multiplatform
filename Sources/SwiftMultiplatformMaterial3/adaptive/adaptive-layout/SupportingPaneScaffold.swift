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

/// Content with a supporting pane beside it, or under it on a tall narrow window.
public func SupportingPaneScaffold(directive: PaneScaffoldDirective, value: ThreePaneScaffoldValue,
                                   mainPane: @escaping (ThreePaneScaffoldPaneScope) -> Void,
                                   supportingPane: @escaping (ThreePaneScaffoldPaneScope) -> Void,
                                   modifier: Modifier = .empty,
                                   extraPane: ((ThreePaneScaffoldPaneScope) -> Void)? = nil,
                                   paneExpansionDragHandle: ((ThreePaneScaffoldScope, PaneExpansionState) -> Void)? = nil,
                                   paneExpansionState: PaneExpansionState? = nil,
                                   file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    // Closures by what they captured (SameFunction): bare, they never compare equal, and every resize frame would run the whole scaffold.
    restartable(siteKey(file, line, column), [directive, value, modifier, SameFunction(mainPane), SameFunction(supportingPane), SameFunction(extraPane), SameFunction(paneExpansionDragHandle), paneExpansionState as Any]) {
        ThreePaneScaffold(modifier: modifier.fillMaxSize(), scaffoldDirective: directive, scaffoldValue: value,
                          paneOrder: SupportingPaneScaffoldDefaults.PaneOrder, secondaryPane: supportingPane, tertiaryPane: extraPane,
                          paneExpansionState: paneExpansionState, paneExpansionDragHandle: paneExpansionDragHandle, primaryPane: mainPane,
                          file: file, line: line, column: column)
    }
}

public func SupportingPaneScaffold(directive: PaneScaffoldDirective, scaffoldState: any ThreePaneScaffoldState,
                                   mainPane: @escaping (ThreePaneScaffoldPaneScope) -> Void,
                                   supportingPane: @escaping (ThreePaneScaffoldPaneScope) -> Void,
                                   modifier: Modifier = .empty,
                                   extraPane: ((ThreePaneScaffoldPaneScope) -> Void)? = nil,
                                   paneExpansionDragHandle: ((ThreePaneScaffoldScope, PaneExpansionState) -> Void)? = nil,
                                   paneExpansionState: PaneExpansionState? = nil,
                                   file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    // Closures by what they captured (SameFunction): bare, they never compare equal, and every resize frame would run the whole scaffold.
    restartable(siteKey(file, line, column), [directive, ObjectIdentifier(scaffoldState), modifier, SameFunction(mainPane), SameFunction(supportingPane), SameFunction(extraPane), SameFunction(paneExpansionDragHandle), paneExpansionState as Any]) {
        ThreePaneScaffold(modifier: modifier.fillMaxSize(), scaffoldDirective: directive, scaffoldState: scaffoldState,
                          paneOrder: SupportingPaneScaffoldDefaults.PaneOrder, secondaryPane: supportingPane, tertiaryPane: extraPane,
                          paneExpansionState: paneExpansionState, paneExpansionDragHandle: paneExpansionDragHandle, primaryPane: mainPane,
                          file: file, line: line, column: column)
    }
}

public enum SupportingPaneScaffoldDefaults {
    public static func adaptStrategies(mainPaneAdaptStrategy: AdaptStrategy = .Hide,
                                       supportingPaneAdaptStrategy: AdaptStrategy = .Reflow(SupportingPaneScaffoldRole.Main),
                                       extraPaneAdaptStrategy: AdaptStrategy = .Hide) -> ThreePaneScaffoldAdaptStrategies {
        ThreePaneScaffoldAdaptStrategies(primaryPaneAdaptStrategy: mainPaneAdaptStrategy, secondaryPaneAdaptStrategy: supportingPaneAdaptStrategy,
                                         tertiaryPaneAdaptStrategy: extraPaneAdaptStrategy)
    }
    static let PaneOrder = ThreePaneScaffoldHorizontalOrder(.Primary, .Secondary, .Tertiary)
}

public enum SupportingPaneScaffoldRole {
    public static let Main = ThreePaneScaffoldRole.Primary
    public static let Supporting = ThreePaneScaffoldRole.Secondary
    public static let Extra = ThreePaneScaffoldRole.Tertiary
}
#endif
