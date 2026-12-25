#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)
import SwiftMultiplatformRuntime

/// A slider on a glass pill. Drag or tap; with a keyboard or remote, left and right move it by `step`.
public func GlassSlider(value: Float, onValueChange: @escaping (Float) -> Void, hazeState: HazeState, modifier: Modifier = .empty, range: ClosedRange<Float> = 0...1, step: Float? = nil, onValueChangeFinished: (() -> Void)? = nil,
                        file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    let source = remember(file: file, line: line, column: column) { MutableInteractionSource() }, focused = source.collectIsFocusedAsState().value, dragged = remember(file: file, line: line, column: column) { mutableStateOf(false) }
    let colors = LocalGlassColors.current, shape = Shape.rounded(18), rtl = LocalLayoutDirection.current == .rtl, span = range.upperBound - range.lowerBound, by = step ?? span / 20
    let thumb = animateFloatState(focused || dragged.value ? 1 : 0.7, file: file, line: line, column: column)
    let now = rememberUpdatedState((value, onValueChange, onValueChangeFinished), file: file, line: line, column: column), width = remember(file: file, line: line, column: column) { SliderWidth() }
    func snapped(_ v: Float) -> Float {
        let v = min(max(v, range.lowerBound), range.upperBound)
        guard let step, step > 0 else { return v }
        return min(range.lowerBound + ((v - range.lowerBound) / step).rounded() * step, range.upperBound)
    }
    func at(_ x: CGFloat) -> Float { let f = Float(min(max((x - 18) / max(width.value - 36, 1), 0), 1)); return snapped(range.lowerBound + span * (rtl ? 1 - f : f)) }
    let fraction = CGFloat(span > 0 ? min(max((value - range.lowerBound) / span, 0), 1) : 0)
    Box(modifier.fillMaxWidth().height(36).onSizeChanged { width.value = $0.width }.clip(shape).controlGlass(hazeState, shape, colors, tint: colors.tint(colors.isDark ? 0.16 : 0.3), blur: 6, border: focused ? 0.55 : 0.2)
        .semantics(file: file, line: line, column: column) {
            $0.progressBarRangeInfo = ProgressBarRangeInfo(value, range)
            $0.setProgress { v in let v = snapped(v); if v != now.value.0 { now.value.1(v); now.value.2?() }; return true }
        }
        .onKeyEvent(file: file, line: line, column: column) { e in
            guard e.type == .keyDown, e.key == .DirectionLeft || e.key == .DirectionRight else { return false }
            now.value.1(snapped(now.value.0 + ((e.key == .DirectionLeft) != rtl ? -by : by))); now.value.2?()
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
#endif
