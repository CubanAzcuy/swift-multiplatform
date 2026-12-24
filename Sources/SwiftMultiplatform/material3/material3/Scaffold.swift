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
// Modified for SwiftMultiplatform: translated to Swift, with systemBarsForVisualComponents from internal/SystemBarsDefaultInsets.android.kt.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

/// A screen's frame: bars at the top and bottom, a floating button and messages. `content` gets the room the bars take, as padding.
public func Scaffold(modifier: Modifier = .empty, topBar: @escaping () -> Void = {}, bottomBar: @escaping () -> Void = {}, snackbarHost: @escaping () -> Void = {}, floatingActionButton: @escaping () -> Void = {},
                     floatingActionButtonPosition: FabPosition = .End, containerColor: Color? = nil, contentColor: Color? = nil, contentWindowInsets: WindowInsets? = nil,
                     file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping (EdgeInsets) -> Void) {
    restartable(siteKey(file, line, column), [modifier, SameClosure(f: topBar), SameClosure(f: bottomBar), SameClosure(f: snackbarHost), SameClosure(f: floatingActionButton), floatingActionButtonPosition, containerColor as Any, contentColor as Any, contentWindowInsets as Any, SameFunction(content)]) {
        let color = containerColor ?? LocalMaterialColorScheme.current.background, insets = contentWindowInsets ?? ScaffoldDefaults.contentWindowInsets
        let consumed = remember(file: file, line: line, column: column) { Ref(WindowInsets.zero) }, padding = remember(file: file, line: line, column: column &+ 1) { Ref(EdgeInsets()) }
        Surface(modifier.onConsumedWindowInsetsChanged { consumed.value = $0 }, color: color, contentColor: contentColor ?? contentColorFor(color), file: file, line: line, column: column) {
            SubcomposeLayout { scope, c in
                scaffold(scope, c, insets.exclude(consumed.value), floatingActionButtonPosition, topBar, bottomBar, snackbarHost, floatingActionButton, padding, content)
            }
        }
    }
}

private enum ScaffoldLayoutContent { case topBar, mainContent, snackbar, fab, bottomBar }

private func scaffold(_ s: SubcomposeMeasureScope, _ c: Constraints, _ insets: WindowInsets, _ position: FabPosition, _ topBar: @escaping () -> Void, _ bottomBar: @escaping () -> Void, _ snackbar: @escaping () -> Void,
                      _ fab: @escaping () -> Void, _ padding: Ref<EdgeInsets>, _ content: @escaping (EdgeInsets) -> Void) -> MeasureResult {
    let d = s.density, width = c.maxW, height = c.maxH, loose = Constraints(minW: 0, maxW: width, minH: 0, maxH: height), space: CGFloat = 16, rtl = s.layoutDirection == .rtl
    func px(_ v: CGFloat) -> CGFloat { (v * d).rounded() / d }
    func half(_ v: CGFloat) -> CGFloat { (v * d / 2 + 0.0001).rounded(.towardZero) / d }
    let inner = Constraints(minW: 0, maxW: max(0, width - insets.left - insets.right), minH: 0, maxH: max(0, height - insets.bottom))
    func measure(_ id: ScaffoldLayoutContent, _ c: Constraints, _ body: @escaping () -> Void) -> [Placeable] { s.subcompose(id, body).map { $0.measure(c) } }
    func tallest(_ p: [Placeable]) -> CGFloat? { p.map(\.height).max() }
    let top = measure(.topBar, loose, topBar), snacks = measure(.snackbar, inner, snackbar), snackHeight = tallest(snacks) ?? 0, snackWidth = snacks.map(\.width).max() ?? 0
    let fabs = measure(.fab, inner, fab).filter { $0.width != 0 && $0.height != 0 }, fabWidth = fabs.map(\.width).max() ?? 0, fabHeight = tallest(fabs) ?? 0
    let fabX: CGFloat, atStart = px(space) + insets.left, atEnd = width - px(space) - fabWidth - insets.right
    switch position { case .Start: fabX = rtl ? atEnd : atStart; case .End, .EndOverlay: fabX = rtl ? atStart : atEnd; case .Center: fabX = half(width - fabWidth + insets.left - insets.right) }
    let bottom = measure(.bottomBar, loose, bottomBar), bar = tallest(bottom)
    let fabUp: CGFloat? = fabs.isEmpty ? nil : fabHeight + px(space) + (bar == nil || position == .EndOverlay ? insets.bottom : bar!)
    let snackUp = snackHeight == 0 ? 0 : snackHeight + (fabUp ?? bar ?? insets.bottom)
    let room = EdgeInsets(left: insets.left, top: top.isEmpty ? insets.top : tallest(top)!, right: insets.right, bottom: bar ?? insets.bottom)
    if padding.value != room { padding.value = room; s.host.refresh(ScaffoldLayoutContent.mainContent) }
    let main = measure(.mainContent, loose) { content(padding.value) }
    return s.layout(width, height) { _ in
        for p in top { p.place(x: 0, y: 0, zIndex: 1) }
        for p in main { p.place(x: 0, y: 0, zIndex: 0) }
        for p in snacks { p.place(x: half(width - snackWidth + insets.left - insets.right), y: height - snackUp, zIndex: 2) }
        for p in fabs { p.place(x: fabX, y: height - fabUp!, zIndex: 4) }
        for p in bottom { p.place(x: 0, y: height - (bar ?? 0), zIndex: 3) }
    }
}

public enum ScaffoldDefaults {
    public static var contentWindowInsets: WindowInsets { .systemBarsForVisualComponents }
}

/// Where the floating button goes; over the bottom bar with `EndOverlay`.
public enum FabPosition { case Start, Center, End, EndOverlay }

extension Modifier {
    /// Insets that stand for Compose's PaddingValues: left is the start and right the end, also from right to left.
    func paddingRelative(_ p: EdgeInsets) -> Modifier { padding(start: p.left, top: p.top, end: p.right, bottom: p.bottom) }
}
extension Modifier {
    /// For insets that stand for Compose's PaddingValues: left is the start and right the end, also from right to left.
    func paddingRelative(_ p: EdgeInsets) -> Modifier { padding(start: p.left, top: p.top, end: p.right, bottom: p.bottom) }
}

extension WindowInsets {
    static var systemBarsForVisualComponents: WindowInsets { systemBars.union(displayCutout) }
}

/// Something remembered that nothing watches.
final class Ref<T> { var value: T; init(_ v: T) { value = v } }

extension Modifier {
    /// Tells which insets something further out has already taken, before the content is measured.
    func onConsumedWindowInsetsChanged(_ block: @escaping (WindowInsets) -> Void) -> Modifier { then(ConsumedInsetsElement(block: block)) }
}
struct ConsumedInsetsElement: ModifierNodeElement {
    let block: (WindowInsets) -> Void
    static func == (a: Self, b: Self) -> Bool { false }
    func create() -> ConsumedInsetsNode { let n = ConsumedInsetsNode(); n.block = block; return n }
    func update(_ node: ConsumedInsetsNode) { node.block = block }
}
final class ConsumedInsetsNode: ModifierNode, LayoutModifierNode, ModifierLocalModifierNode {
    var block: (WindowInsets) -> Void = { _ in }
    var providedLocals: [ObjectIdentifier: Any] = [:]
    func measure(_ measurable: Measurable, _ c: Constraints) -> MeasureResult {
        block(current(ModifierLocalConsumedWindowInsets))
        let p = measurable.measure(c)
        return layout(p.width, p.height) { _ in p.place(x: 0, y: 0) }
    }
}
#endif
