/*
 * Copyright 2019 The Android Open Source Project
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
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#else
import UIKit
#endif
import SwiftMultiplatformRuntime

/// Compose's MultiModalInjectionScope: touch, mouse, keys, rotary and trackpad in one block, on one clock.
public final class MultiModalInjectionScope: InjectionScope {
    let context: InjectionContext
    init(_ context: InjectionContext) { self.context = context }

    public var visibleSize: CGSize { context.bounds.size }
    public var viewConfiguration: ViewConfiguration { context.viewConfiguration }
    public func advanceEventTime(_ millis: Int64 = TouchInjectionScope.eventPeriodMillis) { context.advanceEventTime(millis) }

    public func touch(_ block: (TouchInjectionScope) throws -> Void) rethrows { try block(TouchInjectionScope(context)) }
    public func mouse(_ block: (MouseInjectionScope) throws -> Void) rethrows { try block(MouseInjectionScope(context)) }
    public func key(_ block: (KeyInjectionScope) throws -> Void) rethrows { try block(KeyInjectionScope(context)) }
    public func rotary(_ block: (RotaryInjectionScope) throws -> Void) rethrows { try block(RotaryInjectionScope(context)) }
    /// A touch pad that is not the screen (glasses, a remote): its events go to what has the focus, positions are the pad's own.
    public func indirectPointer(_ primaryDirectionalMotionAxis: IndirectPointerEventPrimaryDirectionalMotionAxis, inputDeviceSize: CGSize,
                                _ block: (IndirectPointerInjectionScope) throws -> Void) rethrows {
        try block(IndirectPointerInjectionScope(context, inputDeviceSize, primaryDirectionalMotionAxis))
    }
    public func trackpad(_ block: (TrackpadInjectionScope) throws -> Void) rethrows { try block(TrackpadInjectionScope(context)) }
}

public extension SemanticsNodeInteraction {
    /// Compose's performMultiModalInput.
    @discardableResult
    func performMultiModalInput(_ block: (MultiModalInjectionScope) throws -> Void) throws -> Self {
        let n = try fetchSemanticsNode("Failed to inject multi-modal input")
        guard let v = test.host(of: n) else { return self }
        let configuration = n.node.layoutNode.map { LocalViewConfiguration.value(in: $0.compositionLocals) } ?? ViewConfiguration()
        let input = test.input(for: v)
        // A refused call is thrown also when the block then throws: it would fail a later block otherwise.
        do { try block(MultiModalInjectionScope(InjectionContext(test: test, view: v, bounds: n.boundsInRoot, viewConfiguration: configuration))) }
        catch { try input.throwFailure(); throw error }
        try input.throwFailure()
        return self
    }
    /// Compose's performTouchInput: gestures in the node's local coordinates (points), on virtual time.
    @discardableResult
    func performTouchInput(_ block: (TouchInjectionScope) throws -> Void) throws -> Self {
        try performMultiModalInput { try $0.touch(block) }
    }
    @discardableResult
    func performMouseInput(_ block: (MouseInjectionScope) throws -> Void) throws -> Self {
        try performMultiModalInput { try $0.mouse(block) }
    }
    @discardableResult
    func performTrackpadInput(_ block: (TrackpadInjectionScope) throws -> Void) throws -> Self {
        try performMultiModalInput { try $0.trackpad(block) }
    }
    @discardableResult
    func performKeyInput(_ block: (KeyInjectionScope) throws -> Void) throws -> Self {
        try performMultiModalInput { try $0.key(block) }
    }
    @discardableResult
    func performRotaryScrollInput(_ block: (RotaryInjectionScope) throws -> Void) throws -> Self {
        try performMultiModalInput { try $0.rotary(block) }
    }
}
#endif
