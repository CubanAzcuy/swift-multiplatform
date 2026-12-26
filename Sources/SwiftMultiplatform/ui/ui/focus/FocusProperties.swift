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
// Modified for SwiftMultiplatform: translated to Swift: a class, as the receiver is changed in place.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

public final class FocusProperties {
    public var canFocus = true
    public var next: FocusRequester = .Default
    public var previous: FocusRequester = .Default
    public var up: FocusRequester = .Default
    public var down: FocusRequester = .Default
    public var left: FocusRequester = .Default
    public var right: FocusRequester = .Default
    public var start: FocusRequester = .Default
    public var end: FocusRequester = .Default
    /// The focus is about to come into this group, or to leave it: send it elsewhere with a FocusRequester, or stop it.
    public var onEnter: (FocusEnterExitScope) -> Void = { _ in }
    public var onExit: (FocusEnterExitScope) -> Void = { _ in }
    /// Where the focus is inside the element, in its own coordinates.
    public var focusRect: CGRect = FocusProperties.UnsetFocusRect

    @available(*, deprecated, renamed: "onEnter")
    public var enter: (FocusDirection) -> FocusRequester {
        get { { _ in .Default } }
        set { onEnter = FocusProperties.toUsingEnterExitScope(newValue) }
    }
    @available(*, deprecated, renamed: "onExit")
    public var exit: (FocusDirection) -> FocusRequester {
        get { { _ in .Default } }
        set { onExit = FocusProperties.toUsingEnterExitScope(newValue) }
    }

    public static let UnsetFocusRect = CGRect(x: CGFloat.nan, y: .nan, width: .nan, height: .nan)
    var hasFocusRect: Bool { !focusRect.origin.x.isNaN }

    init() {}

    private static func toUsingEnterExitScope(_ f: @escaping (FocusDirection) -> FocusRequester) -> (FocusEnterExitScope) -> Void {
        { scope in
            let r = f(scope.requestedFocusDirection)
            if r === FocusRequester.Cancel { scope.cancelFocusChange() } else if r !== FocusRequester.Default { r.requestFocus() }
        }
    }
}

public final class FocusEnterExitScope {
    public let requestedFocusDirection: FocusDirection
    private(set) var isCanceled = false
    init(_ d: FocusDirection) { requestedFocusDirection = d }
    /// The focus stays where it is.
    public func cancelFocusChange() { isCanceled = true }
    @available(*, deprecated, renamed: "cancelFocusChange()")
    public func cancelFocus() { cancelFocusChange() }
}

public extension Modifier {
    /// Compose's `focusProperties { canFocus = …; next = requester }`.
    __consuming func focusProperties(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                         _ scope: @escaping (FocusProperties) -> Void) -> Modifier {
        let box = memoLambda(file, line, column, scope)
        return then(FocusPropertiesElement(scope: box, generation: box.generation))
    }
}

private struct FocusPropertiesElement: ModifierNodeElement {
    let scope: Lambda<(FocusProperties) -> Void>
    /// The box stays the same when its closure is replaced; this tells, and `canFocus = false` then takes the focus away.
    let generation: Int
    func create() -> FocusPropertiesNode { FocusPropertiesNode(scope) }
    func update(_ node: FocusPropertiesNode) { node.focusPropertiesScope = scope; node.invalidateFocusProperties() }
}

private final class FocusPropertiesNode: ModifierNode, FocusPropertiesModifierNode {
    var focusPropertiesScope: Lambda<(FocusProperties) -> Void>
    init(_ s: Lambda<(FocusProperties) -> Void>) { focusPropertiesScope = s }
    func applyFocusProperties(_ properties: FocusProperties) { focusPropertiesScope.fn(properties) }
}
#endif
