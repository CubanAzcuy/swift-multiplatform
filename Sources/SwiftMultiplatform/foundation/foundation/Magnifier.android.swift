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
// Modified for SwiftMultiplatform: translated to Swift. Kotlin's PlatformMagnifiers makes and shows Android's Magnifier and copies the screen again after each frame. Lengths are points, no Density is handed to the closures. Apple's is Magnifier.swift.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

public enum MagnifierDefaults {
    /// "No position": hides the magnifier (Compose's Offset.Unspecified).
    public static let unspecified = CGPoint(x: CGFloat.nan, y: CGFloat.nan)
}

public extension Modifier {
    /// Compose's `Modifier.magnifier`: a magnifying glass over what is at `sourceCenter` (this element's coordinates). It shows from Android 9
    /// on; from Android 10 on the other values count too. Return `MagnifierDefaults.unspecified` from `sourceCenter` to hide it.
    /// `caretRect` is for the iPhone's. Linux has none.
    __consuming func magnifier(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                   sourceCenter: @escaping () -> CGPoint,
                   magnifierCenter: (() -> CGPoint)? = nil, onSizeChanged: ((CGSize) -> Void)? = nil, zoom: CGFloat = .nan, size: CGSize = .zero,
                   cornerRadius: CGFloat = .nan, elevation: CGFloat = .nan, clip: Bool = true, caretRect: (() -> CGRect?)? = nil) -> Modifier {
        let source = memoLambda(file, line, column, sourceCenter), center = magnifierCenter.map { memoLambda(file, line, column &+ 1, $0) }
        let changed = onSizeChanged.map { memoLambda(file, line, column &+ 2, $0) }
        return then(MagnifierElement(source: source, center: center, onSizeChanged: changed,
                                     look: MagnifierLook(zoom: zoom, size: size, cornerRadius: cornerRadius, elevation: elevation, clip: clip),
                                     generations: [source.generation, center?.generation ?? 0, changed?.generation ?? 0]))
    }
}

/// What Android's Magnifier is built with. Nan and an empty size leave it Android's own.
struct MagnifierLook: Equatable {
    var zoom: CGFloat, size: CGSize, cornerRadius: CGFloat, elevation: CGFloat, clip: Bool
    static func == (a: Self, b: Self) -> Bool {
        func same(_ x: CGFloat, _ y: CGFloat) -> Bool { x == y || x.isNaN && y.isNaN }
        return same(a.zoom, b.zoom) && a.size == b.size && same(a.cornerRadius, b.cornerRadius) && same(a.elevation, b.elevation) && a.clip == b.clip
    }
}

struct MagnifierElement: ModifierNodeElement {
    let source: LambdaBox<() -> CGPoint>, center: LambdaBox<() -> CGPoint>?, onSizeChanged: LambdaBox<(CGSize) -> Void>?
    let look: MagnifierLook
    /// The boxes keep their identity when a closure is replaced; this says it was, so that the node hears of it.
    let generations: [Int]
    static func == (a: Self, b: Self) -> Bool {
        a.source === b.source && a.center === b.center && a.onSizeChanged === b.onSizeChanged && a.look == b.look && a.generations == b.generations
    }
    func create() -> MagnifierNode { MagnifierNode(self) }
    func update(_ n: MagnifierNode) { n.spec = self; n.onObservedReadsChanged() }
    func inspectableProperties(_ info: inout InspectorInfo) {
        info.name = "magnifier"
        info.properties = [("zoom", look.zoom), ("size", look.size), ("cornerRadius", look.cornerRadius), ("elevation", look.elevation), ("clippingEnabled", look.clip)]
    }
}

/// Compose's `MagnifierPositionInRoot`: what a magnifier looks at, for tests and tools; not finite while it is hidden.
let MagnifierPositionInRoot = SemanticsPropertyKey<() -> CGPoint>(name: "MagnifierPositionInRoot")

final class MagnifierNode: ModifierNode, ObserverModifierNode, GlobalPositionAwareModifierNode, SemanticsModifierNode {
    private var sourceCenterInRoot = MagnifierDefaults.unspecified
    func applySemantics(_ receiver: SemanticsPropertyReceiver) { receiver[MagnifierPositionInRoot] = { [weak self] in self?.sourceCenterInRoot ?? MagnifierDefaults.unspecified } }
    var spec: MagnifierElement
    private var placed: LayoutCoordinates?, shownSize: CGSize?, isShowing = false
    private var id: Int32 { Int32(truncatingIfNeeded: ObjectIdentifier(self).hashValue) }
    init(_ s: MagnifierElement) { spec = s }

    override func onDetach() { dismiss(); shownSize = nil }
    func onObservedReadsChanged() { observeReads { updateMagnifier() } }
    func onGloballyPositioned(_ c: LayoutCoordinates) { placed = c; onObservedReadsChanged() }

    private var show: MagnifierCall? { (owner?.rootOwner as? ComposeView)?.magnifier }

    private func updateMagnifier() {
        guard isAttached, let placed else { return }
        let source = spec.source.fn()
        guard source.x.isFinite, source.y.isFinite else { return dismiss() }
        let given = spec.center?.fn(), px = PixelGrid.scale
        let from = placed.localToRoot(source)
        sourceCenterInRoot = from
        let to = given.flatMap { $0.x.isFinite && $0.y.isFinite ? placed.localToRoot($0) : nil }
        let l = spec.look
        guard let size = show?(id, [from.x * px, from.y * px, (to?.x ?? .nan) * px, (to?.y ?? .nan) * px, l.zoom, l.size.width * px, l.size.height * px,
                                    l.cornerRadius * px, l.elevation * px, l.clip ? 1 : 0].map { Float($0) }) else { return }
        isShowing = true
        let points = CGSize(width: size.width / px, height: size.height / px)
        if points != shownSize { shownSize = points; spec.onSizeChanged?.fn(points) }
    }
    private func dismiss() {
        sourceCenterInRoot = MagnifierDefaults.unspecified
        guard isShowing else { return }
        isShowing = false
        _ = show?(id, [])
    }
}

/// Shows the magnifier `id` with these numbers, or hides it without any; its size in pixels.
typealias MagnifierCall = (_ id: Int32, _ values: [Float]) -> CGSize
#endif
