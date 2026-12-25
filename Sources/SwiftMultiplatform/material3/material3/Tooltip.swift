/*
 * Copyright 2023 The Android Open Source Project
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
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

/// Shows `tooltip` by `content` on a long press, under the mouse or with the keyboard's focus.
public func TooltipBox(positionProvider: PopupPositionProvider, tooltip: @escaping (TooltipScope) -> Void, state: TooltipState, modifier: Modifier = .empty, onDismissRequest: (() -> Void)? = nil, focusable: Bool = false,
                       enableUserInput: Bool = true, hasAction: Bool = false, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [positionProvider, SameFunction(tooltip), state, modifier, SameClosure(f: onDismissRequest), focusable, enableUserInput, hasAction, SameClosure(f: content)]) {
        let transition = updateTransition(transitionState: state.transition, file: file, line: line, column: column)
        let scope = remember(ObjectIdentifier(positionProvider), file: file, line: line, column: column) { TooltipScope(positionProvider) }
        let scale = transition.animateFloat(transitionSpec: { _ in MotionSchemeKeyTokens.fastSpatial }, file: file, line: line, column: column) { $0 ? 1 : 0.8 }
        let alpha = transition.animateFloat(transitionSpec: { _ in MotionSchemeKeyTokens.fastEffects }, file: file, line: line, column: column &+ 1) { $0 ? 1 : 0 }
        BasicTooltipBox(positionProvider: scope, tooltip: {
            Box(Modifier.empty.graphicsLayer { g in let s = CGFloat(scale.value); g.scaleX = s; g.scaleY = s; g.alpha = CGFloat(alpha.value) }) { tooltip(scope) }
        }, state: state, modifier: modifier, onDismissRequest: onDismissRequest, focusable: focusable, enableUserInput: enableUserInput, hasAction: hasAction, file: file, line: line, column: column, content: content)
    }
}

/// Where a tooltip's content is composed: it knows where the tooltip and its anchor are, for the caret.
public final class TooltipScope: PopupPositionProvider {
    private let provider: PopupPositionProvider
    struct Placed: Equatable { var tooltip = CGRect.zero, anchor = CGRect.zero, window = CGSize.zero }
    let placed = mutableStateOf(Placed())
    init(_ provider: PopupPositionProvider) { self.provider = provider }
    /// The provider the box was given, for a caret of your own.
    public func obtainPositionProvider() -> PopupPositionProvider { provider }
    public func calculatePosition(anchorBounds: CGRect, windowSize: CGSize, layoutDirection: LayoutDirection, popupContentSize: CGSize) -> CGPoint {
        let at = provider.calculatePosition(anchorBounds: anchorBounds, windowSize: windowSize, layoutDirection: layoutDirection, popupContentSize: popupContentSize)
        let new = Placed(tooltip: CGRect(origin: at, size: popupContentSize), anchor: anchorBounds, window: windowSize)
        if placed.untrackedValue != new { placed.value = new }
        return at
    }

    /// A few words in a small dark box.
    public func PlainTooltip(modifier: Modifier = .empty, caretShape: TooltipCaretShape? = nil, maxWidth: CGFloat = TooltipDefaults.plainTooltipMaxWidth, shape: Shape? = nil, contentColor: Color? = nil,
                             containerColor: Color? = nil, tonalElevation: CGFloat = 0, shadowElevation: CGFloat = 0, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
        restartable(siteKey(file, line, column), [self, modifier, caretShape as Any, maxWidth, shape as Any, contentColor as Any, containerColor as Any, tonalElevation, shadowElevation, SameClosure(f: content)]) {
            let shape = shape ?? TooltipDefaults.plainTooltipContainerShape
            Surface(modifier, shape: caretShape.map { self.withCaret(shape, $0) } ?? shape, color: containerColor ?? TooltipDefaults.plainTooltipContainerColor, tonalElevation: tonalElevation, shadowElevation: shadowElevation,
                    file: file, line: line, column: column) {
                Box(Modifier.empty.sizeIn(minWidth: TooltipMinWidth, minHeight: TooltipMinHeight, maxWidth: maxWidth).padding(horizontal: 8, vertical: 4)) {
                    ProvideContentColorTextStyle(contentColor ?? TooltipDefaults.plainTooltipContentColor, PlainTooltipTokens.supportingTextFont(LocalMaterialTypography.current), content: content)
                }
            }
        }
    }

    /// A box with a title, some text and a button.
    public func RichTooltip(modifier: Modifier = .empty, title: (() -> Void)? = nil, action: (() -> Void)? = nil, caretShape: TooltipCaretShape? = nil, maxWidth: CGFloat = TooltipDefaults.richTooltipMaxWidth, shape: Shape? = nil,
                            colors: RichTooltipColors? = nil, tonalElevation: CGFloat = 0, shadowElevation: CGFloat = 3, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, text: @escaping () -> Void) {
        restartable(siteKey(file, line, column), [self, modifier, SameClosure(f: title), SameClosure(f: action), caretShape as Any, maxWidth, shape as Any, colors as Any, tonalElevation, shadowElevation, SameClosure(f: text)]) {
            let shape = shape ?? TooltipDefaults.richTooltipContainerShape, c = colors ?? TooltipDefaults.richTooltipColors(), type = LocalMaterialTypography.current
            Surface(modifier.sizeIn(minWidth: TooltipMinWidth, minHeight: TooltipMinHeight, maxWidth: maxWidth), shape: caretShape.map { self.withCaret(shape, $0) } ?? shape, color: c.containerColor, tonalElevation: tonalElevation,
                    shadowElevation: shadowElevation, file: file, line: line, column: column) {
                Column(Modifier.empty.padding(horizontal: 16)) {
                    if let title { Box(Modifier.empty.paddingFromBaseline(top: 28)) { ProvideContentColorTextStyle(c.titleContentColor, RichTooltipTokens.subheadFont(type), content: title) } }
                    let room = title == nil && action == nil ? Modifier.empty.padding(vertical: 4) : Modifier.empty.paddingFromBaseline(top: 24).padding(EdgeInsets(bottom: 16))
                    Box(room) { ProvideContentColorTextStyle(c.contentColor, RichTooltipTokens.supportingTextFont(type), content: text) }
                    if let action {
                        Box(Modifier.empty.requiredHeightIn(min: 36).padding(EdgeInsets(bottom: 8))) { ProvideContentColorTextStyle(c.actionContentColor, RichTooltipTokens.actionLabelTextFont(type), content: action) }
                    }
                }
            }
        }
    }

    /// The box with a little triangle that points at the anchor, on the side where that is.
    private func withCaret(_ shape: Shape, _ caret: TooltipCaretShape) -> Shape {
        let at = placed.value, side = (provider as? TooltipPositionProviderImpl)?.type.isSideways == true
        let below = at.tooltip.minY > at.anchor.minY, right = at.tooltip.minX > at.anchor.minX, w = caret.caretSize.width / 2, h = caret.caretSize.height, middle = caretX(at.tooltip.width, at.window.width, at.anchor)
        return GenericShape { path, size, direction in
            switch shape.createOutline(size: size, layoutDirection: direction) {
            case .rectangle(let r): path.addRect(r)
            case let .rounded(r, a, b, c, d): path.addRoundRect(r, topLeft: a, topRight: b, bottomRight: c, bottomLeft: d)
            case .generic(let q): path.addPath(q)
            }
            // One pixel into the box, so that no line shows between them. The points go round the same way as the box's.
            let e = 1 / PixelGrid.scale, p: [CGPoint]
            if side {
                let x = right ? 0 : size.width, out: CGFloat = right ? -1 : 1, y = size.height / 2
                p = [CGPoint(x: x - e * out, y: y - w), CGPoint(x: x, y: y - w), CGPoint(x: x + h * out, y: y), CGPoint(x: x, y: y + w), CGPoint(x: x - e * out, y: y + w)]
            } else {
                let y = below ? 0 : size.height, out: CGFloat = below ? -1 : 1
                p = [CGPoint(x: middle - w, y: y - e * out), CGPoint(x: middle - w, y: y), CGPoint(x: middle, y: y + h * out), CGPoint(x: middle + w, y: y), CGPoint(x: middle + w, y: y - e * out)]
            }
            let points = (side ? !right : below) ? Array(p.reversed()) : p
            path.moveTo(points[0].x, points[0].y)
            for q in points.dropFirst() { path.lineTo(q.x, q.y) }
            path.close()
        }
    }
}

func caretX(_ width: CGFloat, _ window: CGFloat, _ anchor: CGRect) -> CGFloat {
    let middle = anchor.midX
    if width >= window { return middle }
    if middle - width / 2 < 0 { return middle + max(width - window, -anchor.minX) }
    if middle + width / 2 > window { return middle + min(width - anchor.maxX, 0) }
    return width / 2
}

/// The triangle that points at the anchor.
public struct TooltipCaretShape: Equatable { public var caretSize: CGSize }

public struct RichTooltipColors: Equatable { public var containerColor, contentColor, titleContentColor, actionContentColor: Color }

extension TooltipScope {
    /// The tooltip the library puts on its own icon buttons: a screen reader says it as it comes up.
    func PlainTooltipInternal(_ text: String) {
        PlainTooltip(modifier: Modifier.empty.semantics { $0.liveRegion = .assertive; $0.paneTitle = text }) { Text(text) }
    }
}

public enum TooltipDefaults {
    public static var plainTooltipContainerShape: Shape { PlainTooltipTokens.containerShape(LocalMaterialShapes.current) }
    public static var plainTooltipContainerColor: Color { PlainTooltipTokens.containerColor(LocalMaterialColorScheme.current) }
    public static var plainTooltipContentColor: Color { PlainTooltipTokens.supportingTextColor(LocalMaterialColorScheme.current) }
    public static var richTooltipContainerShape: Shape { RichTooltipTokens.containerShape(LocalMaterialShapes.current) }
    public static let caretSize = CGSize(width: 16, height: 8), plainTooltipMaxWidth: CGFloat = 200, richTooltipMaxWidth: CGFloat = 320
    public static func caretShape(_ caretSize: CGSize = TooltipDefaults.caretSize) -> TooltipCaretShape { TooltipCaretShape(caretSize: caretSize) }
    public static func richTooltipColors(containerColor: Color? = nil, contentColor: Color? = nil, titleContentColor: Color? = nil, actionContentColor: Color? = nil) -> RichTooltipColors {
        let c = LocalMaterialColorScheme.current, t = RichTooltipTokens.self
        return RichTooltipColors(containerColor: containerColor ?? t.containerColor(c), contentColor: contentColor ?? t.supportingTextColor(c), titleContentColor: titleContentColor ?? t.subheadColor(c),
                                 actionContentColor: actionContentColor ?? t.actionLabelTextColor(c))
    }
    /// Beside the anchor on that side, or on the other one when there is no room.
    public static func rememberTooltipPositionProvider(_ positioning: TooltipAnchorPosition, spacingBetweenTooltipAndAnchor: CGFloat = 4, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> PopupPositionProvider {
        remember(positioning, spacingBetweenTooltipAndAnchor, file: file, line: line, column: column) { TooltipPositionProviderImpl(positioning, PixelGrid.round(spacingBetweenTooltipAndAnchor)) }
    }
}

public extension TooltipDefaults {
    static func rememberPlainTooltipPositionProvider(spacingBetweenTooltipAndAnchor: CGFloat = 4, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> PopupPositionProvider {
        anchored(spacingBetweenTooltipAndAnchor, file, line, column) { a, _, p in a.minX + PixelGrid.halved(a.width - p.width) }
    }
    static func rememberRichTooltipPositionProvider(spacingBetweenTooltipAndAnchor: CGFloat = 4, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> PopupPositionProvider {
        anchored(spacingBetweenTooltipAndAnchor, file, line, column) { a, w, p in
            // From the anchor's start; from its end, or centred, when the screen's edge is in the way.
            var x = a.minX
            if x + p.width > w.width { x = a.maxX - p.width; if x < 0 { x = a.minX + PixelGrid.halved(a.width - p.width) } }
            return x
        }
    }
    static func rememberTooltipPositionProvider(spacingBetweenTooltipAndAnchor: CGFloat = 4, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> PopupPositionProvider {
        anchored(spacingBetweenTooltipAndAnchor, file, line, column) { a, w, p in
            let x = a.minX + PixelGrid.halved(a.width - p.width)
            if x < 0 { return a.minX }
            return x + p.width > w.width ? a.maxX - p.width : x
        }
    }
    /// Above the anchor, or below it when there is no room.
    private static func anchored(_ spacing: CGFloat, _ file: StaticString, _ line: UInt, _ column: UInt,
                                 _ x: @escaping (CGRect, CGSize, CGSize) -> CGFloat) -> PopupPositionProvider {
        let space = PixelGrid.round(spacing)
        return remember(space, file: file, line: line, column: column) { AboveTooltipPositionProvider(space, x) }
    }
}

private final class AboveTooltipPositionProvider: PopupPositionProvider {
    let space: CGFloat, x: (CGRect, CGSize, CGSize) -> CGFloat
    init(_ space: CGFloat, _ x: @escaping (CGRect, CGSize, CGSize) -> CGFloat) { self.space = space; self.x = x }
    func calculatePosition(anchorBounds a: CGRect, windowSize w: CGSize, layoutDirection: LayoutDirection, popupContentSize p: CGSize) -> CGPoint {
        var y = a.minY - p.height - space
        if y < 0 { y = a.maxY + space }
        return CGPoint(x: x(a, w, p), y: y)
    }
}

public enum TooltipAnchorPosition: Hashable {
    case above, below, left, right, start, end
    var isSideways: Bool { self != .above && self != .below }
}

private final class TooltipPositionProviderImpl: PopupPositionProvider {
    let type: TooltipAnchorPosition, space: CGFloat
    init(_ type: TooltipAnchorPosition, _ space: CGFloat) { self.type = type; self.space = space }
    func calculatePosition(anchorBounds a: CGRect, windowSize w: CGSize, layoutDirection: LayoutDirection, popupContentSize p: CGSize) -> CGPoint {
        func inside(_ v: CGFloat, _ room: CGFloat) -> CGFloat { min(max(v, 0), max(0, room)) }
        var x: CGFloat, y: CGFloat
        if type.isSideways {
            let left = type == .left || type == (layoutDirection == .ltr ? .start : .end)
            if left { x = a.minX - p.width - space; if x < 0 { x = a.maxX + space } } else { x = a.maxX + space; if x + p.width > w.width { x = a.minX - p.width - space } }
            y = PixelGrid.halved(a.minY + a.maxY - p.height)
        } else {
            x = a.minX + PixelGrid.halved(a.width - p.width)
            if type == .below { y = a.maxY + space; if y + p.height > w.height { y = a.minY - p.height - space } } else { y = a.minY - p.height - space; if y < 0 { y = a.maxY + space } }
        }
        return CGPoint(x: inside(x, w.width - p.width), y: inside(y, w.height - p.height))
    }
}

public enum TooltipPriority: Int { case `default`, userInput, preventUserInput }

/// Whether a tooltip shows. Only one does at a time. One that isn't persistent goes away by itself after 1.5 seconds.
public final class TooltipState {
    public let transition: MutableTransitionState<Bool>, isPersistent: Bool
    /// Its own MutatorMutex: it neither dismisses the tooltip that is up nor is dismissed by one (a Label's).
    var hasOwnMutex = false
    nonisolated(unsafe) private static weak var showing: TooltipState?
    nonisolated(unsafe) private static var showingPriority = TooltipPriority.default
    private var token = 0, waiting: CheckedContinuation<Void, Never>?
    public init(initialIsVisible: Bool = false, isPersistent: Bool = true) { transition = MutableTransitionState(initialIsVisible); self.isPersistent = isPersistent }
    public var isVisible: Bool { transition.currentState || transition.targetState }

    /// Returns when it goes away, or, for `.preventUserInput`, when its time is over.
    @MainActor public func show(_ priority: TooltipPriority = .default) async {
        // One at a time, as Compose's MutatorMutex: one that matters less doesn't take the place of one that is up.
        if !hasOwnMutex {
            if let other = TooltipState.showing {
                if other.transition.targetState, priority.rawValue < TooltipState.showingPriority.rawValue { return }
                if other !== self { other.dismiss() }
            }
            TooltipState.showing = self; TooltipState.showingPriority = priority
        }
        token += 1
        let my = token
        resume()
        transition.targetState = true
        if isPersistent || priority == .userInput {
            await withTaskCancellationHandler { await withCheckedContinuation { waiting = $0 } } onCancel: { Task { @MainActor in if self.token == my { self.resume() } } }
        } else {
            try? await Task.sleep(nanoseconds: UInt64(BasicTooltipDefaults.TooltipDuration) * 1_000_000)
        }
        if my == token, priority != .preventUserInput { dismiss() }
    }
    public func dismiss() { transition.targetState = false; resume() }
    public func onDispose() { resume() }
    private func resume() { let w = waiting; waiting = nil; w?.resume() }
}

public func rememberTooltipState(initialIsVisible: Bool = false, isPersistent: Bool = false, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> TooltipState {
    remember(isPersistent, file: file, line: line, column: column) { TooltipState(initialIsVisible: initialIsVisible, isPersistent: isPersistent) }
}

let TooltipMinHeight: CGFloat = 24, TooltipMinWidth: CGFloat = 40
#endif
