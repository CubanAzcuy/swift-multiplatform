/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if canImport(UIKit)
import UIKit

/// Compose's MagnifierStyle-era API, mapped to the native iOS text loupe.
public enum MagnifierDefaults {
    /// "No position": hides the magnifier (Compose's Offset.Unspecified).
    public static let unspecified = CGPoint(x: CGFloat.nan, y: CGFloat.nan)
}

/// Compose's `MagnifierPositionInRoot`: what a magnifier looks at, for tests and tools; not finite while it is hidden.
let MagnifierPositionInRoot = SemanticsPropertyKey<() -> CGPoint>(name: "MagnifierPositionInRoot")

public extension Modifier {
    /// Compose's `Modifier.magnifier(sourceCenter, magnifierCenter, onSizeChanged, zoom, size, cornerRadius,
    /// elevation, clip)`. On iOS 17+ this drives the system text loupe (`UITextLoupeSession`), so it looks and
    /// moves exactly like UITextView's loupe. Return `MagnifierDefaults.unspecified` from `sourceCenter` to hide it.
    /// Zoom, size, corner radius, elevation, clip and magnifierCenter are the system's (Apple doesn't expose them) and are
    /// ignored; `onSizeChanged` is never called. The parameters are accepted for source compatibility. `caretRect` (local) makes the loupe track a caret, as UIKit's text views do.
    __consuming func magnifier(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                   sourceCenter: @escaping () -> CGPoint,
                   magnifierCenter: (() -> CGPoint)? = nil, onSizeChanged: ((CGSize) -> Void)? = nil, zoom: CGFloat = .nan, size: CGSize = .zero,
                   cornerRadius: CGFloat = .nan, elevation: CGFloat = .nan, clip: Bool = true, caretRect: (() -> CGRect?)? = nil) -> Modifier {
        let source = memoLambda(file, line, column, sourceCenter), caret = caretRect.map { memoLambda(file, line, column &+ 1, $0) }
        return then(MagnifierElement(source: source, caret: caret, generations: [source.generation, caret?.generation ?? 0]))
    }
}

struct MagnifierElement: ModifierNodeElement {
    let source: LambdaBox<() -> CGPoint>
    let caret: LambdaBox<() -> CGRect?>?
    /// The boxes keep their identity when a closure is replaced; this says it was, so that the node hears of it.
    let generations: [Int]
    static func == (a: Self, b: Self) -> Bool { a.source === b.source && a.caret === b.caret && a.generations == b.generations }
    func create() -> MagnifierNode { MagnifierNode(self) }
    func update(_ n: MagnifierNode) { n.spec = self; n.refresh() }
}

final class MagnifierNode: ModifierNode, ObserverModifierNode, GlobalPositionAwareModifierNode, SemanticsModifierNode {
    private var sourceCenterInRoot = MagnifierDefaults.unspecified
    func applySemantics(_ receiver: SemanticsPropertyReceiver) { receiver[MagnifierPositionInRoot] = { [weak self] in self?.sourceCenterInRoot ?? MagnifierDefaults.unspecified } }
    var spec: MagnifierElement
    private var session: AnyObject?          // UITextLoupeSession (iOS 17+)
    private var placed: LayoutCoordinates?

    init(_ s: MagnifierElement) { spec = s }

    override func onAttach() { refresh() }
    override func onDetach() { end() }
    func onObservedReadsChanged() { refresh() }
    func onGloballyPositioned(_ c: LayoutCoordinates) {
        placed = c
        refresh()
    }

    func refresh() {
        guard isAttached else { return }
        var p = MagnifierDefaults.unspecified
        var caret: CGRect? = nil
        observeReads {
            p = spec.source.fn()
            caret = spec.caret?.fn()
        }
        guard p.x.isFinite, p.y.isFinite else { end(); return }
        guard let placed else { return }        // where it is isn't known yet, as on Android
        sourceCenterInRoot = placed.localToRoot(p)
        show(at: sourceCenterInRoot, caret: caret.map { placed.boxInRoot(local: $0) })
    }

    private func show(at p: CGPoint, caret: CGRect?) {
        #if !os(tvOS)
        guard #available(iOS 17.0, macCatalyst 17.0, *), let view = owner?.rootOwner as? UIView else { return }
        if let s = session as? UITextLoupeSession {
            s.move(to: p, withCaretRect: caret ?? .zero, trackingCaret: caret != nil)
        } else {
            session = UITextLoupeSession.begin(at: p, fromSelectionWidgetView: nil, in: view)
        }
        #endif
    }

    private func end() {
        #if !os(tvOS)
        if #available(iOS 17.0, macCatalyst 17.0, *), let s = session as? UITextLoupeSession { s.invalidate() }
        #endif
        session = nil
        sourceCenterInRoot = MagnifierDefaults.unspecified
    }

    /// Test hook: whether a loupe session is live.
    var isShowing: Bool { session != nil }
}
#endif
