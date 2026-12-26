/*
 * Copyright 2026 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift; the facts come from the platform's MediaQuery file.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// What the window and the device are like, for a UI that adapts: `mediaQuery { $0.windowWidth >= 600 && $0.pointerPrecision == .Fine }`.
public protocol UiMediaScope {
    var windowPosture: WindowPosture { get }
    /// In points. They change while a window is resized; the composable that reads the scope (also `derivedMediaQuery`) recomposes with them.
    var windowWidth: Dp { get }
    var windowHeight: Dp { get }
    /// The most exact pointer there is.
    var pointerPrecision: PointerPrecision { get }
    var keyboardKind: KeyboardKind { get }
    var hasMicrophone: Bool { get }
    var hasCamera: Bool { get }
    /// How far away one usually looks at it.
    var viewingDistance: ViewingDistance { get }
}

public struct WindowFold: Hashable {
    public let state: FoldState, orientation: FoldOrientation
    public init(state: FoldState, orientation: FoldOrientation) { self.state = state; self.orientation = orientation }
}
public struct WindowPosture: Hashable {
    public let folds: [WindowFold]
    public init(_ folds: [WindowFold]) { self.folds = folds }
    public var isFlat: Bool { !folds.contains { $0.state == .HalfOpened } }
    /// Half open with the fold across: the lower half lies on the table.
    public var isTabletop: Bool { folds.contains { $0.state == .HalfOpened && $0.orientation == .Horizontal } }
}
public enum FoldState { case Flat, HalfOpened }
public enum FoldOrientation { case Horizontal, Vertical }
public enum PointerPrecision: Int {
    /// A mouse, a trackpad or a pen; a finger; a game controller or a remote; nothing.
    case Fine, Coarse, Blunt, None
}
public enum KeyboardKind { case Physical, Virtual, None }
public enum ViewingDistance { case Near, Medium, Far }

/// Previews and tests provide one of their own.
public let LocalUiMediaScope = compositionLocalWithComputedDefaultOf { scope -> UiMediaScope in
    DeviceMediaScope(window: scope.currentValue(LocalWindowInfo), insets: scope.currentValue(LocalWindowInsetsHolder))
}

public func mediaQuery<T>(_ query: (UiMediaScope) -> T) -> T { query(LocalUiMediaScope.current) }

public func derivedMediaQuery<T: Equatable>(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, _ query: @escaping (UiMediaScope) -> T) -> DerivedState<T> {
    let scope = rememberUpdatedState(LocalUiMediaScope.current, file: file, line: line, column: column), current = rememberUpdatedState(query, file: file, line: line, column: column &+ 1)
    return remember(file: file, line: line, column: column &+ 2) { derivedStateOf { current.value(scope.value) } }
}

public extension CompositionLocalConsumerModifierNode {
    func mediaQuery<T>(_ query: (UiMediaScope) -> T) -> T { query(currentValueOf(LocalUiMediaScope)) }
}

struct DeviceMediaScope: UiMediaScope {
    let window: WindowInfo, insets: WindowInsetsHolder
    var windowWidth: Dp { window.containerDpSize.width }
    var windowHeight: Dp { window.containerDpSize.height }
    var windowPosture: WindowPosture {
        WindowPosture(window.foldingFeatures.map { WindowFold(state: $0.state == .halfOpened ? .HalfOpened : .Flat, orientation: $0.orientation == .horizontal ? .Horizontal : .Vertical) })
    }
    var keyboardKind: KeyboardKind { hasPhysicalKeyboard ? .Physical : isImeVisible ? .Virtual : .None }
}
#endif
