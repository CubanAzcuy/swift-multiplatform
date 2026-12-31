#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)
import SwiftMultiplatformRuntime
import SwiftMultiplatform

/// A slider on a glass pill. Drag or tap; with a keyboard or remote, left and right move it by `step` while it has the focus.
public func GlassSlider(value: Float, onValueChange: @escaping (Float) -> Void, hazeState: HazeState, modifier: Modifier = .empty, range: ClosedRange<Float> = 0...1, step: Float? = nil, onValueChangeFinished: (() -> Void)? = nil,
                        style: GlassControlStyle = .platform, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    let source = remember(file: file, line: line, column: column) { MutableInteractionSource() }, focused = source.collectIsFocusedAsState().value, dragged = remember(file: file, line: line, column: column) { mutableStateOf(false) }
    let colors = LocalGlassColors.current, shape = Shape.rounded(18), rtl = LocalLayoutDirection.current == .rtl, span = range.upperBound - range.lowerBound
    let tv = style == .tv, f = rememberGlassFocus(tv && focused, false, file: file, line: line, column: column)
    let thumb = animateFloatState(focused || dragged.value ? 1 : 0.7, file: file, line: line, column: column)
    let now = rememberUpdatedState((value, onValueChange, onValueChangeFinished), file: file, line: line, column: column), width = remember(file: file, line: line, column: column) { SliderWidth() }
    let move: (Bool) -> Void = { left in now.value.1(GlassSliderSteps.moved(now.value.0, left: left, rtl: rtl, in: range, step: step)); now.value.2?() }
    #if os(tvOS)
    // The remote's left and right are presses of the view, not keys.
    let view = LocalView.current
    DisposableEffect(focused, rtl, range.lowerBound, range.upperBound, step, file: file, line: line, column: column) {
        let presses = MainActor.assumeIsolated { focused ? view.map { GlassRemotePresses($0, move) } : nil }
        return { MainActor.assumeIsolated { presses?.remove() } }
    }
    #endif
    func at(_ x: CGFloat) -> Float { let f = Float(min(max((x - 18) / max(width.value - 36, 1), 0), 1)); return GlassSliderSteps.snapped(range.lowerBound + span * (rtl ? 1 - f : f), in: range, step: step) }
    let fraction = CGFloat(span > 0 ? min(max((value - range.lowerBound) / span, 0), 1) : 0)
    let placed = tv ? modifier.glassTVLift(f, shape: shape, file: file, line: line, column: column) : modifier
    let glass = placed.fillMaxWidth().height(36).onSizeChanged { width.value = $0.width }.clip(shape).controlGlass(hazeState, shape, colors, tint: colors.tint(colors.isDark ? 0.16 : 0.3), blur: 6, border: focused ? 0.55 : 0.2)
    Box((tv ? glass.glassTVShine(f, radius: 18, file: file, line: line, column: column) : glass)
        .semantics(file: file, line: line, column: column) {
            $0.progressBarRangeInfo = ProgressBarRangeInfo(value, range)
            $0.setProgress { v in let v = GlassSliderSteps.snapped(v, in: range, step: step); if v != now.value.0 { now.value.1(v); now.value.2?() }; return true }
        }
        .onKeyEvent(file: file, line: line, column: column) { e in
            guard e.type == .keyDown, e.key == .DirectionLeft || e.key == .DirectionRight else { return false }
            move(e.key == .DirectionLeft)
            return true
        }
        .focusable(interactionSource: source)
        .pointerInput(ObjectIdentifier(width), rtl, range.lowerBound, range.upperBound, step) { scope in try await scope.detectTapGestures(onTap: { p in now.value.1(at(p.x)); now.value.2?() }) }
        .pointerInput(ObjectIdentifier(source), rtl, range.lowerBound, range.upperBound, step) { scope in
            try await scope.detectHorizontalDragGestures(onDragStart: { p in dragged.value = true; now.value.1(at(p.x)) }, onDragEnd: { dragged.value = false; now.value.2?() }, onDragCancel: { dragged.value = false; now.value.2?() },
                                                         onHorizontalDrag: { c, _ in c.consume(); now.value.1(at(c.position.x)) })
        }
        .drawBehind(file: file, line: line, column: column) { s in
            let inset: CGFloat = 18, w = s.size.width - 36, y = s.size.height / 2, x = w * fraction, left = rtl ? inset + w - x : inset
            s.drawRoundRect(Color(1, 1, 1, 0.25), topLeft: CGPoint(x: inset, y: y - 2), size: CGSize(width: w, height: 4), cornerRadius: 2)
            if x > 0 { s.drawRoundRect(Color(1, 1, 1, 0.85), topLeft: CGPoint(x: left, y: y - 2), size: CGSize(width: x, height: 4), cornerRadius: 2) }
            s.drawCircle(Color(1, 1, 1), radius: 10 * CGFloat(thumb.value), center: CGPoint(x: rtl ? left : inset + x, y: y))
        }, file: file, line: line, column: column) {}
}
private final class SliderWidth { var value: CGFloat = 0 }

#if os(tvOS)
/// Hears the remote's left and right while the slider has the focus. An arrow of a keyboard comes as a key and is left to `onKeyEvent`.
@MainActor private final class GlassRemotePresses: NSObject, UIGestureRecognizerDelegate {
    private let move: (Bool) -> Void
    private var added: [UIGestureRecognizer] = []
    init(_ view: UIView, _ move: @escaping (Bool) -> Void) {
        self.move = move
        super.init()
        for (type, action) in [(UIPress.PressType.leftArrow, #selector(left)), (.rightArrow, #selector(right))] {
            let g = UITapGestureRecognizer(target: self, action: action)
            g.allowedPressTypes = [NSNumber(value: type.rawValue)]
            g.allowedTouchTypes = []
            g.delegate = self
            view.addGestureRecognizer(g)
            added.append(g)
        }
    }
    func remove() { for g in added { g.view?.removeGestureRecognizer(g) }; added = [] }
    @objc private func left() { move(true) }
    @objc private func right() { move(false) }
    func gestureRecognizer(_ g: UIGestureRecognizer, shouldReceive press: UIPress) -> Bool { press.key == nil }
}
#endif
#endif
