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
import SwiftMultiplatform

/// Shows `tooltip` by `content` on a long press, under the mouse or with the keyboard's focus.
public func TooltipBox(positionProvider: PopupPositionProvider, tooltip: @escaping (TooltipScope) -> Void, state: TooltipState, modifier: Modifier = .empty, onDismissRequest: (() -> Void)? = nil, focusable: Bool = false,
                       enableUserInput: Bool = true, hasAction: Bool = false, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [positionProvider, SameFunction(tooltip), state, modifier, SameClosure(f: onDismissRequest), focusable, enableUserInput, hasAction, SameClosure(f: content)]) {
        let transition = updateTransition(transitionState: state.transition, file: file, line: line, column: column)
        let anchorBounds = remember(file: file, line: line, column: column) { mutableStateOf(LayoutCoordinates?.none) }
        let scope = remember(ObjectIdentifier(positionProvider), file: file, line: line, column: column) { TooltipScope({ anchorBounds.value }, positionProvider) }
        let tooltipPosition = remember(file: file, line: line, column: column) { mutableStateOf(CGPoint?.none) }
        // Which corner of the anchor the tooltip is by: its content starts again when that changes, so that the caret follows.
        let tooltipSide = remember(file: file, line: line, column: column) {
            derivedStateOf { () -> Int in
                guard let anchor = anchorBounds.value, let popup = tooltipPosition.value else { return 0 }
                let at = anchor.positionOnScreen
                if popup.x <= at.x { return popup.y < at.y ? 1 : 3 }
                return popup.y < at.y ? 2 : 4
            }
        }
        let scale = transition.animateFloat(transitionSpec: { _ in MotionSchemeKeyTokens.fastSpatial }, file: file, line: line, column: column) { $0 ? 1 : 0.8 }
        let alpha = transition.animateFloat(transitionSpec: { _ in MotionSchemeKeyTokens.fastEffects }, file: file, line: line, column: column &+ 1) { $0 ? 1 : 0 }
        BasicTooltipBox(positionProvider: positionProvider, tooltip: {
            Box(Modifier.empty.onGloballyPositioned { tooltipPosition.value = $0.positionOnScreen }) {
                key(tooltipSide.value) {
                    Box(Modifier.empty.graphicsLayer { g in let s = CGFloat(scale.value); g.scaleX = s; g.scaleY = s; g.alpha = CGFloat(alpha.value) }) { tooltip(scope) }
                }
            }
        }, state: state, modifier: modifier, onDismissRequest: onDismissRequest, focusable: focusable, enableUserInput: enableUserInput, hasAction: hasAction, file: file, line: line, column: column) {
            Box(Modifier.empty.onGloballyPositioned { anchorBounds.value = $0 }) { content() }
        }
    }
}

/// Where a tooltip's content is composed: it knows where the anchor is, and how the tooltip is placed.
public final class TooltipScope {
    private let anchor: () -> LayoutCoordinates?, provider: PopupPositionProvider
    init(_ anchor: @escaping () -> LayoutCoordinates?, _ provider: PopupPositionProvider) { self.anchor = anchor; self.provider = provider }
    /// The element the tooltip is by, once it is placed.
    public func obtainAnchorBounds() -> LayoutCoordinates? { anchor() }
    /// The provider the box was given, for a caret of your own.
    public func obtainPositionProvider() -> PopupPositionProvider { provider }

    /// A few words in a small dark box.
    public func PlainTooltip(modifier: Modifier = .empty, caretShape: Shape? = nil, maxWidth: CGFloat = TooltipDefaults.plainTooltipMaxWidth, shape: Shape? = nil, contentColor: Color? = nil,
                             containerColor: Color? = nil, tonalElevation: CGFloat = 0, shadowElevation: CGFloat = 0, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
        restartable(siteKey(file, line, column), [self, modifier, caretShape as Any, maxWidth, shape as Any, contentColor as Any, containerColor as Any, tonalElevation, shadowElevation, SameClosure(f: content)]) {
            let shape = shape ?? TooltipDefaults.plainTooltipContainerShape
            let (tooltipModifier, tooltipShape) = self.withCaret(shape, caretShape, file: file, line: line, column: column)
            Surface(tooltipModifier.then(modifier), shape: tooltipShape, color: containerColor ?? TooltipDefaults.plainTooltipContainerColor, tonalElevation: tonalElevation, shadowElevation: shadowElevation,
                    file: file, line: line, column: column) {
                Box(Modifier.empty.sizeIn(minWidth: TooltipMinWidth, minHeight: TooltipMinHeight, maxWidth: maxWidth).padding(horizontal: 8, vertical: 4)) {
                    CompositionLocalProvider(LocalContentColor.provides(contentColor ?? TooltipDefaults.plainTooltipContentColor), LocalTextStyle.provides(PlainTooltipTokens.supportingTextFont(LocalMaterialTypography.current)), content: content)
                }
            }
        }
    }

    /// A box with a title, some text and a button.
    public func RichTooltip(modifier: Modifier = .empty, title: (() -> Void)? = nil, action: (() -> Void)? = nil, caretShape: Shape? = nil, maxWidth: CGFloat = TooltipDefaults.richTooltipMaxWidth, shape: Shape? = nil,
                            colors: RichTooltipColors? = nil, tonalElevation: CGFloat = 0, shadowElevation: CGFloat = 3, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, text: @escaping () -> Void) {
        restartable(siteKey(file, line, column), [self, modifier, SameClosure(f: title), SameClosure(f: action), caretShape as Any, maxWidth, shape as Any, colors as Any, tonalElevation, shadowElevation, SameClosure(f: text)]) {
            let shape = shape ?? TooltipDefaults.richTooltipContainerShape, c = colors ?? TooltipDefaults.richTooltipColors(), type = LocalMaterialTypography.current
            let (tooltipModifier, tooltipShape) = self.withCaret(shape, caretShape, file: file, line: line, column: column)
            Surface(tooltipModifier.then(modifier).sizeIn(minWidth: TooltipMinWidth, minHeight: TooltipMinHeight, maxWidth: maxWidth), shape: tooltipShape, color: c.containerColor, tonalElevation: tonalElevation,
                    shadowElevation: shadowElevation, file: file, line: line, column: column) {
                Column(Modifier.empty.padding(horizontal: 16)) {
                    if let title { Box(Modifier.empty.paddingFromBaseline(top: 28)) { CompositionLocalProvider(LocalContentColor.provides(c.titleContentColor), LocalTextStyle.provides(RichTooltipTokens.subheadFont(type)), content: title) } }
                    let room = title == nil && action == nil ? Modifier.empty.padding(vertical: 4) : Modifier.empty.paddingFromBaseline(top: 24).padding(EdgeInsets(bottom: 16))
                    Box(room) { CompositionLocalProvider(LocalContentColor.provides(c.contentColor), LocalTextStyle.provides(RichTooltipTokens.supportingTextFont(type)), content: text) }
                    if let action {
                        Box(Modifier.empty.requiredHeightIn(min: 36).padding(EdgeInsets(bottom: 8))) { CompositionLocalProvider(LocalContentColor.provides(c.actionContentColor), LocalTextStyle.provides(RichTooltipTokens.actionLabelTextFont(type)), content: action) }
                    }
                }
            }
        }
    }

    /// With a caret: the box's shape joined with a little triangle, moved to the side of the tooltip that faces the anchor.
    private func withCaret(_ shape: Shape, _ caret: Shape?, file: StaticString, line: UInt, column: UInt) -> (Modifier, Shape) {
        guard let caret else { return (.empty, shape) }
        let matrix = remember(file: file, line: line, column: column) { mutableStateOf(Matrix()) }
        let direction = LocalLayoutDirection.current, window = tooltipBounds()
        let at = matrix.value
        // The same Shape until one of its parts changes (shapes compare, but don't hash).
        let made = remember(file: file, line: line, column: column) { Ref<(shape: Shape, caret: Shape, at: Matrix, out: Shape)?>(nil) }
        if made.value.map({ $0.shape != shape || $0.caret != caret || $0.at != at }) ?? true {
            made.value = (shape, caret, at, GenericShape { path, size, direction in
                let triangle = caret.createOutline(size: size, layoutDirection: direction).path.copy()
                triangle.transform(at)
                path.op(shape.createOutline(size: size, layoutDirection: direction).path, triangle, operation: .union)
            })
        }
        let combined = made.value!.out
        let anchor = self.anchor, provider = self.provider
        return (Modifier.empty.onGloballyPositioned { tooltip in
            guard let anchor = anchor(), anchor.isAttached else { return }
            let at = caretMatrix(tooltip: CGRect(origin: tooltip.positionOnScreen, size: tooltip.size), anchor: CGRect(origin: anchor.positionOnScreen, size: anchor.size),
                                 window: window.width, provider: provider, direction: direction)
            if matrix.untrackedValue != at { matrix.value = at }
        }, combined)
    }
}

/// Where the caret goes in the tooltip, and which way it points.
private func caretMatrix(tooltip: CGRect, anchor: CGRect, window: CGFloat, provider: PopupPositionProvider, direction: LayoutDirection) -> Matrix {
    let below = tooltip.minY > anchor.minY, right = tooltip.minX > anchor.minX
    let type = (provider as? TooltipPositionProviderImpl)?.type
    var matrix = Matrix()
    if let type, type.isSideways {
        let x: CGFloat = right ? 0 : tooltip.width
        matrix.translate(x: Float(x), y: Float(tooltip.height / 2))
        matrix.rotateZ(right ? 90 : -90)
    } else {
        matrix.translate(x: Float(caretX(tooltip.width, window, anchor)), y: Float(below ? 0 : tooltip.height))
        if below { matrix.rotateX(180) }
    }
    return matrix
}

func caretX(_ width: CGFloat, _ window: CGFloat, _ anchor: CGRect) -> CGFloat {
    let middle = anchor.midX
    if width >= window { return middle }
    if middle - width / 2 < 0 { return middle + max(width - window, -anchor.minX) }
    if middle + width / 2 > window { return middle + min(width - anchor.maxX, 0) }
    return width / 2
}

/// The triangle that points at the anchor, its base at the origin and its tip below it.
public func DefaultTooltipCaretShape(_ caretSize: CGSize = TooltipDefaults.caretSize) -> Shape {
    GenericShape { path, _, _ in
        path.moveTo(0, 0)
        path.lineTo(caretSize.width / 2, 0)
        path.lineTo(0, caretSize.height)
        path.lineTo(-caretSize.width / 2, 0)
        path.close()
    }
}

public struct RichTooltipColors: Equatable {
    public var containerColor, contentColor, titleContentColor, actionContentColor: Color
    public init(containerColor: Color, contentColor: Color, titleContentColor: Color, actionContentColor: Color) {
        self.containerColor = containerColor; self.contentColor = contentColor; self.titleContentColor = titleContentColor; self.actionContentColor = actionContentColor
    }
    public func copy(containerColor: Color? = nil, contentColor: Color? = nil, titleContentColor: Color? = nil, actionContentColor: Color? = nil) -> RichTooltipColors {
        RichTooltipColors(containerColor: containerColor ?? self.containerColor, contentColor: contentColor ?? self.contentColor,
                          titleContentColor: titleContentColor ?? self.titleContentColor, actionContentColor: actionContentColor ?? self.actionContentColor)
    }
}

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
    public static func caretShape() -> Shape { defaultCaretShape }
    public static func caretShape(_ caretSize: CGSize) -> Shape { DefaultTooltipCaretShape(caretSize) }
    nonisolated(unsafe) private static let defaultCaretShape = DefaultTooltipCaretShape()
    public static func richTooltipColors(containerColor: Color? = nil, contentColor: Color? = nil, titleContentColor: Color? = nil, actionContentColor: Color? = nil) -> RichTooltipColors {
        let c = LocalMaterialColorScheme.current, t = RichTooltipTokens.self
        return RichTooltipColors(containerColor: containerColor ?? t.containerColor(c), contentColor: contentColor ?? t.supportingTextColor(c), titleContentColor: titleContentColor ?? t.subheadColor(c),
                                 actionContentColor: actionContentColor ?? t.actionLabelTextColor(c))
    }
    /// Beside the anchor on that side, or on the other one when there is no room.
    public static func rememberTooltipPositionProvider(_ positioning: TooltipAnchorPosition, spacingBetweenTooltipAndAnchor: CGFloat = 4, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> PopupPositionProvider {
        let window = tooltipBounds(), space = PixelGrid.round(spacingBetweenTooltipAndAnchor)
        return remember(positioning, space, window.width, window.height, file: file, line: line, column: column) { TooltipPositionProviderImpl(positioning, space, window) }
    }
}

/// What a tooltip stays inside. On Android popups are drawn inside the ComposeView, which may be only a part of the window.
private func tooltipBounds() -> CGSize {
    #if os(Android) || os(Linux)
    if let view = LocalView.current { _ = LocalConfiguration.current; return view.bounds.size }
    #endif
    return LocalWindowInfo.current.containerSize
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
    public static let Above = TooltipAnchorPosition.above, Below = TooltipAnchorPosition.below, Left = TooltipAnchorPosition.left
    public static let Right = TooltipAnchorPosition.right, Start = TooltipAnchorPosition.start, End = TooltipAnchorPosition.end
    var isSideways: Bool { self != .above && self != .below }
}

private final class TooltipPositionProviderImpl: PopupPositionProvider {
    let type: TooltipAnchorPosition, space: CGFloat, container: CGSize
    init(_ type: TooltipAnchorPosition, _ space: CGFloat, _ container: CGSize) { self.type = type; self.space = space; self.container = container }
    func calculatePosition(anchorBounds a: CGRect, windowSize: CGSize, layoutDirection: LayoutDirection, popupContentSize p: CGSize) -> CGPoint {
        let w = container == .zero ? windowSize : container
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

/// Whether a tooltip shows. With the same `MutatorMutex` only one does at a time. One that isn't persistent goes away by itself after 1.5 seconds.
/// Subclass it for a state of your own.
open class TooltipState {
    public let transition: MutableTransitionState<Bool>, isPersistent: Bool
    private let mutatorMutex: MutatorMutex
    private var token = 0, job: CheckedContinuation<Void, Never>?
    public init(initialIsVisible: Bool = false, isPersistent: Bool = true, mutatorMutex: MutatorMutex = BasicTooltipDefaults.GlobalMutatorMutex) {
        transition = MutableTransitionState(initialIsVisible); self.isPersistent = isPersistent; self.mutatorMutex = mutatorMutex
    }
    open var isVisible: Bool { transition.currentState || transition.targetState }

    /// Returns when it goes away, or, for one that isn't persistent, when its time is over.
    @MainActor open func show(_ mutatePriority: MutatePriority = .default) async {
        await mutatorMutex.mutate(mutatePriority) { [self] in
            token += 1
            let my = token
            resume()
            var time: Task<Void, Never>?
            await withTaskCancellationHandler {
                await withCheckedContinuation { c in
                    if Task.isCancelled { c.resume(); return }
                    transition.targetState = true
                    job = c
                    if !isPersistent && mutatePriority != .userInput {
                        time = Task { @MainActor in
                            try? await Task.sleep(nanoseconds: UInt64(BasicTooltipDefaults.TooltipDuration) * 1_000_000)
                            if !Task.isCancelled, token == my { resume() }
                        }
                    }
                }
            } onCancel: { Task { @MainActor in if self.token == my { self.resume() } } }
            time?.cancel()
            // Not when this state is already being shown again.
            if my == token, mutatePriority != .preventUserInput { dismiss() }
        }
    }
    open func dismiss() { transition.targetState = false; if isPersistent { resume() } }
    open func onDispose() { resume() }
    private func resume() { let j = job; job = nil; j?.resume() }
}

public func rememberTooltipState(initialIsVisible: Bool = false, isPersistent: Bool = false, mutatorMutex: MutatorMutex = BasicTooltipDefaults.GlobalMutatorMutex,
                                 file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> TooltipState {
    remember(isPersistent, ObjectIdentifier(mutatorMutex), file: file, line: line, column: column) { TooltipState(initialIsVisible: initialIsVisible, isPersistent: isPersistent, mutatorMutex: mutatorMutex) }
}

let TooltipMinHeight: CGFloat = 24, TooltipMinWidth: CGFloat = 40
#endif
