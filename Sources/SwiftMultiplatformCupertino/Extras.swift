#if canImport(UIKit)
import UIKit
import SwiftMultiplatform

// Swipe actions, refreshable, full-screen cover, popover, split view, GroupBox, ControlGroup,
// ContentUnavailableView, Gauge, TextEditor, EditButton, materials and glass.

// MARK: - Swipe actions

/// UIContextualAction / SwiftUI `.swipeActions`.
public struct SwipeAction {
    public var title: String
    public var systemImage: String?
    public var tint: Color?
    public var role: ButtonRole?
    public var action: () -> Void
    public init(_ title: String, systemImage: String? = nil, tint: Color? = nil, role: ButtonRole? = nil,
                action: @escaping () -> Void) {
        self.title = title; self.systemImage = systemImage; self.tint = tint; self.role = role; self.action = action
    }
}

/// A list row with UISwipeActionsConfiguration behaviour: drag horizontally to reveal actions (74 pt each),
/// release past half to keep them open, swipe past 60 % of the row to run the first action (full swipe).
/// Snaps with a critically damped spring; rubber-bands beyond the actions when full swipe is off.
public func SwipeActionsRow(leading: [SwipeAction] = [], trailing: [SwipeAction] = [], allowsFullSwipe: Bool = true,
                            modifier: Modifier = .empty,
                            file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    let colors = LocalColorScheme.current
    let offset = remember(file: file, line: line, column: column) { Animatable(Float(0), converter: .float) }
    let width = remember(file: file, line: line, column: column) { mutableStateOf(CGFloat(1)) }
    let scope = rememberCoroutineScope(file: file, line: line, column: column)
    let actionW: CGFloat = 74
    let trailingW = CGFloat(trailing.count) * actionW, leadingW = CGFloat(leading.count) * actionW
    let latest = rememberUpdatedState((leading, trailing, allowsFullSwipe), file: file, line: line, column: column)     // for the gesture, which outlives a composition
    let snap: (CGFloat) -> Void = { target in
        _ = scope.launch { await offset.animateTo(Float(target), animationSpec: CupertinoMotion.viewSpring) }
    }
    func run(_ a: SwipeAction) {
        CupertinoHaptics.impact(.medium)
        if a.role == .destructive {
            _ = scope.launch {
                // Out the way it already is: a leading action to the end side.
                let out = offset.value > 0 || offset.value == 0 && leading.contains { $0.title == a.title } ? width.value : -width.value
                await offset.animateTo(Float(out), animationSpec: CupertinoMotion.viewSpring)
                a.action()
                offset.snapTo(0)
            }
        } else { a.action(); snap(0) }
    }
    let dir: CGFloat = LocalLayoutDirection.current == .rtl ? -1 : 1
    func color(_ a: SwipeAction) -> Color { a.tint ?? (a.role == .destructive ? colors.red : colors.gray) }
    Box(modifier.fillMaxWidth().layoutId(ListRowInfo(fullBleed: true)).clipToBounds()
            .onSizeChanged { width.value = $0.width }
            .semantics {
                $0.customActions = (leading + trailing).map { a in CustomAccessibilityAction(label: a.title) { run(a); return true } }
            }) {
        // Actions revealed behind the row (each grows to fill its share of the revealed width).
        Row(Modifier.matchParentSize()) {
            if !leading.isEmpty {
                Row(Modifier.fillMaxHeight().layout { m, c in
                    let w = max(0, CGFloat(offset.asState.value))
                    let p = m.measure(Constraints(minW: w, maxW: w, minH: c.minH, maxH: c.maxH))
                    return layout(w, p.height) { _ in p.placeRelative(x: 0, y: 0) }
                }) {
                    for a in leading { SwipeButton(a, color: color(a), modifier: Modifier.weight(1)) { run(a) } }
                }
            }
            Spacer(Modifier.weight(1))
            if !trailing.isEmpty {
                Row(Modifier.fillMaxHeight().layout { m, c in
                    let w = max(0, -CGFloat(offset.asState.value))
                    let p = m.measure(Constraints(minW: w, maxW: w, minH: c.minH, maxH: c.maxH))
                    return layout(w, p.height) { _ in p.placeRelative(x: 0, y: 0) }
                }) {
                    for a in trailing.reversed() { SwipeButton(a, color: color(a), modifier: Modifier.weight(1)) { run(a) } }
                }
            }
        }
        // `offset` is toward the start side: the finger and the translation are mirrored right to left.
        Box(Modifier.fillMaxWidth().graphicsLayer { $0.translationX = CGFloat(offset.asState.value) * dir }
                .background(LocalListContext.current?.style == .plain ? colors.background : colors.secondaryGroupedBackground)
                .pointerInput("swipe-actions", dir) { s in
                    var start: CGFloat = 0
                    try await s.detectHorizontalDragGestures(onDragStart: { _ in start = CGFloat(offset.value) }, onDragEnd: {
                        let (leading, trailing, allowsFullSwipe) = latest.value, trailingW = CGFloat(trailing.count) * actionW, leadingW = CGFloat(leading.count) * actionW
                        let x = CGFloat(offset.value), w = width.value
                        if allowsFullSwipe, let first = trailing.first, x < -w * 0.6 { run(first); return }
                        if allowsFullSwipe, let first = leading.first, x > w * 0.6 { run(first); return }
                        if x < -trailingW / 2, !trailing.isEmpty { snap(-trailingW) }
                        else if x > leadingW / 2, !leading.isEmpty { snap(leadingW) }
                        else { snap(0) }
                    }, onDragCancel: { snap(0) }) { change, dx in
                        change.consume()
                        let (leading, trailing, allowsFullSwipe) = latest.value, trailingW = CGFloat(trailing.count) * actionW, leadingW = CGFloat(leading.count) * actionW
                        var x = CGFloat(offset.value) + dx * dir
                        let maxL = allowsFullSwipe && !leading.isEmpty ? width.value : leadingW
                        let maxT = allowsFullSwipe && !trailing.isEmpty ? width.value : trailingW
                        if x > maxL { x = maxL + (x - maxL) * 0.2 }
                        if x < -maxT { x = -maxT + (x + maxT) * 0.2 }
                        if leading.isEmpty { x = min(x, 0) }
                        if trailing.isEmpty { x = max(x, 0) }
                        _ = start
                        MainActor.assumeIsolated { offset.snapTo(Float(x)) }
                    }
                }
                .onTap { _ in if offset.value != 0 { snap(0) } }) {
            content()
        }
    }
}

func SwipeButton(_ a: SwipeAction, color: Color, modifier: Modifier, onClick: @escaping () -> Void) {
    Column(modifier.fillMaxHeight().background(color).clickable(role: .button) { onClick() }
            .semantics(mergeDescendants: true) { $0.contentDescription = a.title },
           verticalArrangement: .center, horizontalAlignment: .center) {
        if let img = a.systemImage { Icon(systemName: img, contentDescription: nil, pointSize: 17, tint: Color(1, 1, 1)) }
        Text(a.title, size: a.systemImage == nil ? 15 : 13, fontWeight: .medium, color: Color(1, 1, 1), maxLines: 1)
    }
}

// MARK: - refreshable

/// SwiftUI's `.refreshable { await reload() }` around scrolling content: UIRefreshControl's pull, spinner
/// and snap-back (PullToRefreshBox), with the refreshing state managed for you.
public func Refreshable(_ modifier: Modifier = .empty, action: @escaping @MainActor () async -> Void,
                        file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    let refreshing = remember(file: file, line: line, column: column) { mutableStateOf(false) }
    let scope = rememberCoroutineScope(file: file, line: line, column: column)
    PullToRefreshBox(isRefreshing: refreshing.value, onRefresh: {
        refreshing.value = true
        _ = scope.launch { await action(); refreshing.value = false }
    }, modifier.fillMaxSize(), file: file, line: line, column: column, content: content)
}

// MARK: - Full-screen cover and popover

/// SwiftUI's `.fullScreenCover(isPresented:)`: slides up over everything (UIKit's presentation spring);
/// cross-fades with Reduce Motion. `LocalDismiss` closes it.
/// `swipeToDismiss`: swiping down, or pulling the content down at its top, takes it away (SwiftUI's cover has only
/// the code way out). A `BackHandler` inside can intercept.
public func FullScreenCover(isPresented: some BindingConvertible<Bool>, swipeToDismiss: Bool = false,
                            file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    let b = isPresented.binding
    let presence = rememberPresence(b.wrappedValue, enter: CupertinoMotion.cover, file: file, line: line, column: column)
    guard presence.isComposed else { return }
    let colors = LocalColorScheme.current
    let height = remember(file: file, line: line, column: column) { mutableStateOf(CGFloat(800)) }
    // The way back of a navigation stack whose root is this cover.
    let nav = remember(file: file, line: line, column: column) { NavigationController() }
    let page = remember(file: file, line: line, column: column) { NavigationPage(id: 0, presentation: .cover, content: {}) }
    nav.scope = rememberCoroutineScope(file: file, line: line, column: column)
    nav.root = page
    nav.rootPresentation = .cover
    nav.returnsAfterExit = false
    nav.onExit = { b.wrappedValue = false }
    let goBack: () -> Void = { MainActor.assumeIsolated { nav.goBack() } }
    FullWindowOverlay(onDismissRequest: goBack, file: file, line: line, column: column) {
        Box(Modifier.fillMaxSize().onSizeChanged { height.value = $0.height; nav.height = $0.height }
                .graphicsLayer {
                    let p = presence.value * CGFloat(nav.progress.asState.value)
                    if CupertinoMotion.reduceMotion && !nav.dragging.value { $0.alpha = p }
                    else { $0.translationY = (1 - p) * height.value }
                }
                .then(swipeToDismiss
                    ? Modifier.pointerInput("cover-swipe", ObjectIdentifier(nav)) { s in try await s.detectInteractiveBack(nav) }
                        .nestedScroll(nav.coverScroll) : .empty)
                .background(colors.background)) {
            CompositionLocalProvider(LocalDismiss.provides(rememberDismissAction(goBack)),
                                     LocalBackDispatcher.provides(page.back), LocalStatusBarCleared.provides(false),
                                     LocalSheet.provides(nil), LocalSheetBarInset.provides(0), content: content)
        }
    }
}

/// SwiftUI's `.popover(isPresented:)`: on an iPad a glass card, at most `width` wide, whose arrow points at the anchor; taps outside
/// dismiss it. In a narrow window it is a sheet, unless `compactAdaptation` (SwiftUI's `.presentationCompactAdaptation`) says otherwise.
public func Popover(isPresented: some BindingConvertible<Bool>, width: CGFloat = 320, arrowEdge: Edge? = nil, modifier: Modifier = .empty,
                    compactAdaptation: PresentationAdaptation = .automatic, presentationBackground: Color? = nil,
                    file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                    anchor: @escaping () -> Void, content: @escaping () -> Void) {
    let b = isPresented.binding
    if Mac.isOn { return MacPopover(isPresented: b, maxWidth: width, modifier: modifier, file: file, line: line, column: column, anchor: anchor, content: content) }
    if !TV.isOn, CupertinoMetrics.isGlass, Pad.isWide || compactAdaptation == .popover {
        return PadPopover(isPresented: b, maxWidth: width, arrowEdge: arrowEdge, background: presentationBackground, modifier: modifier, file: file, line: line, column: column, anchor: anchor, content: content)
    }
    if !TV.isOn, compactAdaptation != .popover {
        Box(modifier) { anchor() }
        return Sheet(isPresented: b, presentationBackground: presentationBackground, file: file, line: line, column: column, content: content)
    }
    let presence = rememberPresence(b.wrappedValue, enter: CupertinoMotion.snappy, exit: CupertinoMotion.easeInOut(0.15),
                                    file: file, line: line, column: column)
    let h = remember(file: file, line: line, column: column) { mutableStateOf(CGFloat(0)) }
    let colors = LocalColorScheme.current
    Box(modifier.onSizeChanged { h.value = $0.height }) {
        anchor()
        if presence.isComposed {
            Popup(alignment: .topStart, offset: CGPoint(x: 0, y: h.value + 8), onDismissRequest: { b.wrappedValue = false }, properties: PopupProperties(focusable: true),
                  file: file, line: line, column: column) {
                let radius: CGFloat = CupertinoMetrics.isGlass ? 26 : 13
                let useGlassPlatter = CupertinoMetrics.isGlass
                let contrast: Float = UIAccessibility.isDarkerSystemColorsEnabled ? 1 : 0
                var platter = Modifier.width(width)
                        .graphicsLayer {
                            let p = presence.value
                            $0.alpha = p
                            if !CupertinoMotion.reduceMotion {
                                // Smooth scale 0.3 → 1 anchored at the attachment edge on a snappy spring.
                                $0.scaleX = 0.3 + 0.7 * p; $0.scaleY = 0.3 + 0.7 * p
                                $0.transformOrigin = TransformOrigin(0.1, 0)
                            }
                        }
                        .shadow(24, shape: .continuous(radius), color: Color(0, 0, 0, 0.22))
                if let presentationBackground {
                    platter = platter.background(presentationBackground, shape: .continuous(radius))
                } else if useGlassPlatter {
                    platter = glassPlatter(platter, radius: radius, blur: 12, refraction: 18, bezel: 14,
                                           tint: colors.isDark ? Color(0.1, 0.1, 0.11, 0.4) : Color(1, 1, 1, 0.5),
                                           highlight: colors.isDark ? 0.55 : 0.45, dark: colors.isDark, contrast: contrast)
                } else {
                    platter = platter.background(colors.isDark ? colors.secondaryBackground : colors.background,
                                                 shape: .continuous(radius))
                }
                Box(platter.clip(.continuous(radius))
                        .semantics { $0.paneTitle = "Popover" }) {
                    ElevatedSurface {
                        CompositionLocalProvider(LocalDismiss.provides(rememberDismissAction { b.wrappedValue = false }), content: content)
                    }
                }
            }
        }
    }
}

// MARK: - NavigationSplitView

public enum NavigationSplitViewVisibility: Equatable { case automatic, all, doubleColumn, detailOnly }

/// How a split view looks.
public enum NavigationSplitViewStyle: Equatable {
    /// The platform's: see `NavigationSplitView`.
    case automatic
    /// On the Mac: the whole window is a see-through sheet with the sidebar straight on it, and the detail is one solid, rounded panel. Without the sidebar the
    /// panel fills the window. In a window with less than 320 pt left beside the sidebar there is one column: the sidebar, or with `.detailOnly` the detail, so
    /// set `.detailOnly` when a row is chosen there. Everywhere else this is `.automatic`.
    case window
}

/// SwiftUI's two-column `NavigationSplitView { sidebar } detail: { … }`: on an iPad a glass panel, 320 pt wide, beside the
/// detail; on compact width it collapses to a NavigationStack whose root is the sidebar.
/// On the Mac the sidebar is a glass panel, 148 pt wide, and stays a column at any width.
public func NavigationSplitView(columnVisibility: (some BindingConvertible<NavigationSplitViewVisibility>)? = Optional<Binding<NavigationSplitViewVisibility>>.none,
                                sidebarWidth: CGFloat? = nil, style: NavigationSplitViewStyle = .automatic, modifier: Modifier = .empty,
                                file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                                sidebar: @escaping () -> Void, detail: @escaping () -> Void) {
    let own = remember(file: file, line: line, column: column) { mutableStateOf(NavigationSplitViewVisibility.automatic) }
    let b = columnVisibility?.binding ?? Binding(own)
    let visible = b.wrappedValue != .detailOnly
    if Mac.isOn {
        if style == .window {
            return MacSheetSplitView(visibility: b, width: sidebarWidth ?? 220, modifier: modifier, file: file, line: line, column: column, sidebar: sidebar, detail: detail)
        }
        MacSplitView(visibility: b, width: sidebarWidth ?? 148, modifier: modifier, file: file, line: line, column: column, sidebar: sidebar, detail: detail)
        return
    }
    if Pad.isWide { return PadSplitView(visibility: b, width: sidebarWidth, modifier: modifier, file: file, line: line, column: column, sidebar: sidebar, content: nil, detail: detail) }
    let colors = LocalColorScheme.current, sidebarWidth = sidebarWidth ?? 320
    let p = animateValueAsState(Float(visible ? 1 : 0), converter: .float, animationSpec: CupertinoMotion.navigation,
                                file: file, line: line, column: column)
    // Above zero or not: reading the value here would compose sidebar and detail again on every frame.
    let shown = remember(file: file, line: line, column: column) { derivedStateOf { p.value > 0 } }
    BoxWithConstraints(modifier.fillMaxSize()) { c in
        if c.maxW < 700 {
            ColumnStack(root: sidebar)
        } else {
            Row(Modifier.fillMaxSize()) {
                Box(Modifier.fillMaxHeight()
                        .layout { m, cons in
                            let w = sidebarWidth * CGFloat(p.value)
                            let placeable = m.measure(Constraints(minW: sidebarWidth, maxW: sidebarWidth, minH: cons.minH, maxH: cons.maxH))
                            return layout(w, placeable.height) { _ in placeable.placeRelative(x: w - sidebarWidth, y: 0) }
                        }
                        .background(colors.groupedBackground)) {
                    ColumnStack(root: sidebar)
                }
                if shown.value { Divider(vertical: true) }
                Box(Modifier.weight(1).fillMaxHeight()) {
                    NavigationStack {
                        ToolbarItems(leading: {
                            ToolbarButton(systemImage: "sidebar.leading") {
                                b.wrappedValue = b.value == .detailOnly ? .all : .detailOnly
                            }
                        })
                        detail()
                    }
                }
            }
        }
    }
}

/// SwiftUI's three-column `NavigationSplitView { sidebar } content: { … } detail: { … }`. On compact width it is a NavigationStack
/// that begins with the sidebar; link from there to the next column's page.
public func NavigationSplitView(columnVisibility: (some BindingConvertible<NavigationSplitViewVisibility>)? = Optional<Binding<NavigationSplitViewVisibility>>.none,
                                sidebarWidth: CGFloat? = nil, style: NavigationSplitViewStyle = .automatic, modifier: Modifier = .empty,
                                file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                                sidebar: @escaping () -> Void, content: @escaping () -> Void, detail: @escaping () -> Void) {
    let own = remember(file: file, line: line, column: column) { mutableStateOf(NavigationSplitViewVisibility.automatic) }
    let b = columnVisibility?.binding ?? Binding(own)
    if Pad.isWide { return PadSplitView(visibility: b, width: sidebarWidth, modifier: modifier, file: file, line: line, column: column, sidebar: sidebar, content: content, detail: detail) }
    if Mac.isOn {
        // The middle column stands in the detail's part of the window.
        func both() {
            Row(Modifier.fillMaxSize()) {
                Box(Modifier.width(260).fillMaxHeight()) { content() }
                Divider(vertical: true)
                Box(Modifier.empty.weight(1).fillMaxHeight()) { detail() }
            }
        }
        if style == .window { return MacSheetSplitView(visibility: b, width: sidebarWidth ?? 220, modifier: modifier, file: file, line: line, column: column, sidebar: sidebar, detail: both) }
        return MacSplitView(visibility: b, width: sidebarWidth ?? 148, modifier: modifier, file: file, line: line, column: column, sidebar: sidebar, detail: both)
    }
    ColumnStack(root: sidebar)
}

// MARK: - Grouping and status

/// SwiftUI's `GroupBox(_:) { content }`: a rounded secondary-background box with an optional bold label.
public func GroupBox(_ title: String? = nil, modifier: Modifier = .empty, content: @escaping () -> Void) {
    let colors = LocalColorScheme.current
    if Mac.isOn {
        // The title stands above the box.
        Column(modifier.fillMaxWidth(), spacing: 4) {
            if let title { Text(title, modifier: .padding(horizontal: 10), style: Mac.text(.small), color: Mac.label(colors.isDark)) }
            Column(Modifier.fillMaxWidth().background(Mac.ink(colors.isDark, 0.03), shape: .continuous(12)).padding(5), content: content)
        }
        return
    }
    // Measured on iOS 26: 2 pt below the title, and a little less with each larger text size.
    let body = scaledFontSize(17, category: LocalConfiguration.current.contentSizeCategory)
    Column(modifier.fillMaxWidth().background(colors.secondaryBackground, shape: .continuous(8))
            .padding(16), spacing: 2 - (body - 17) * 0.07) {
        if let title { Text(title, style: LocalTypography.current.headline, fontWeight: .semiBold) }
        content()
    }
}

/// SwiftUI's `ControlGroup { Button… }`: adjacent buttons in one capsule, separated by hairlines.
public func ControlGroup(modifier: Modifier = .empty, items: [(title: String?, systemImage: String?, action: () -> Void)]) {
    let colors = LocalColorScheme.current
    Row(modifier.height(CupertinoMetrics.isGlass ? 44 : 34).background(colors.tertiaryFill, shape: .rounded(percent: 50))
            .clip(.rounded(percent: 50)), verticalAlignment: .center) {
        for (i, item) in items.enumerated() {
            if i > 0 { Box(Modifier.width(1).fillMaxHeight().padding(vertical: 8).background(colors.separator)) {} }
            Box(Modifier.fillMaxHeight().clickable(role: .button) { item.action() }.padding(horizontal: 16)
                    .semantics { if let t = item.title { $0.contentDescription = t } }, contentAlignment: .center) {
                if let img = item.systemImage { Icon(systemName: img, contentDescription: nil, pointSize: 17, tint: currentTint) }
                else if let t = item.title { Text(t, color: currentTint) }
            }
        }
    }
}

/// SwiftUI's `ContentUnavailableView(_:systemImage:description:)` and `.search(text:)`. The picture grows with the text; where
/// both don't fit, the text stands alone at the top and scrolls.
public func ContentUnavailableView(_ title: String, systemImage: String, description: String? = nil,
                                   modifier: Modifier = .empty, actions: (() -> Void)? = nil) {
    let category = LocalConfiguration.current.contentSizeCategory
    let side: CGFloat = category.isAccessibilityCategory ? 16 : 32
    ViewThatFits(in: .vertical, modifier: modifier.fillMaxSize(), {
        Column(Modifier.fillMaxSize().padding(horizontal: side, vertical: 20), verticalArrangement: .center, horizontalAlignment: .center) {
            Icon(systemName: systemImage, contentDescription: nil, pointSize: scaledFontSize(48, category: category, textStyle: .title2),
                 tint: LocalColorScheme.current.secondaryLabel)
            ContentUnavailableText(title, description, actions)
        }
    }, {
        Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(horizontal: side), horizontalAlignment: .center) {
            ContentUnavailableText(title, description, actions)
        }
    })
}

private func ContentUnavailableText(_ title: String, _ description: String?, _ actions: (() -> Void)?) {
    let typography = LocalTypography.current
    Box(Modifier.height(15)) {}
    Text(title, modifier: Modifier.semantics { $0.heading() }, style: typography.title2, fontWeight: .bold, textAlign: .center)
    if let description {
        Box(Modifier.height(3.33)) {}
        Text(description, style: typography.subheadline, color: LocalColorScheme.current.secondaryLabel, textAlign: .center)
    }
    // SwiftUI keeps the space of the actions when there are none.
    Box(Modifier.height(20)) {}
    if let actions { actions() }
}

public extension ContentUnavailableView_ {
    /// `ContentUnavailableView.search(text:)`.
    static func search(text: String, modifier: Modifier = .empty) {
        ContentUnavailableView("No Results for \u{201C}\(text)\u{201D}", systemImage: "magnifyingglass",
                               description: "Check the spelling or try a new search.", modifier: modifier)
    }
}
/// Namespace for `ContentUnavailableView_.search(text:)` (Swift functions can't carry static members).
public enum ContentUnavailableView_ {}

public enum GaugeStyle: Equatable { case linearCapacity, accessoryCircular, accessoryCircularCapacity }

/// SwiftUI's `Gauge(value:in:)`: a capacity bar, or the circular accessory gauge (open ring with a dot).
public func Gauge(value: Double, in range: ClosedRange<Double> = 0...1, style: GaugeStyle = .linearCapacity,
                  label: String? = nil, currentValueLabel: String? = nil, tint: Color? = nil, modifier: Modifier = .empty) {
    let colors = LocalColorScheme.current
    let accent = tint ?? currentTint
    let f = CGFloat(max(0, min(1, (value - range.lowerBound) / max(.ulpOfOne, range.upperBound - range.lowerBound))))
    switch style {
    case .linearCapacity:
        Column(modifier.fillMaxWidth().semantics(mergeDescendants: true) {
            $0.progressBarRangeInfo = ProgressBarRangeInfo(Float(f))
        }, spacing: 6) {
            if let label { Text(label, style: LocalTypography.current.subheadline) }
            let rtl = LocalLayoutDirection.current == .rtl
            Box(Modifier.fillMaxWidth().height(8).drawBehind { s in
                s.drawRoundRect(colors.fill, size: s.size, cornerRadius: 4)
                s.drawRoundRect(accent, topLeft: CGPoint(x: rtl ? s.size.width * (1 - f) : 0, y: 0), size: CGSize(width: s.size.width * f, height: 8), cornerRadius: 4)
            }) {}
        }
    case .accessoryCircular, .accessoryCircularCapacity:
        Box(modifier.size(58).semantics {
                $0.progressBarRangeInfo = ProgressBarRangeInfo(Float(f))
                if let label { $0.contentDescription = label }
            }
                .drawBehind { s in
                    let start: CGFloat = 135, sweep: CGFloat = 270
                    let r = s.size.width / 2 - 4
                    let c = CGPoint(x: s.size.width / 2, y: s.size.height / 2)
                    let track = Path(), fill = Path()
                    track.addArc(CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r), startAngleDegrees: start, sweepAngleDegrees: sweep)
                    s.drawPath(track, color: colors.fill, style: Stroke(width: 6, cap: .round))
                    if style == .accessoryCircularCapacity {
                        fill.addArc(CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r), startAngleDegrees: start, sweepAngleDegrees: sweep * f)
                        s.drawPath(fill, color: accent, style: Stroke(width: 6, cap: .round))
                    } else {
                        let a = (start + sweep * f) * .pi / 180
                        s.drawCircle(Color(1, 1, 1), radius: 4.5, center: CGPoint(x: c.x + r * cos(a), y: c.y + r * sin(a)))
                        s.drawCircle(accent, radius: 3, center: CGPoint(x: c.x + r * cos(a), y: c.y + r * sin(a)))
                    }
                }, contentAlignment: .center) {
            if let currentValueLabel { Text(currentValueLabel, size: 17, fontWeight: .semiBold) }
        }
    }
}

/// SwiftUI's `TextEditor(text:)`: multi-line editing on the body style. `findNavigator`, `findDisabled` and `replaceDisabled` are SwiftUI's modifiers
/// `.findNavigator(isPresented:)`, `.findDisabled()` and `.replaceDisabled()`; ⌘F opens the find bar too.
/// It is as high as its text. With `.fillMaxSize()` or a height it stays that high and scrolls by itself, as SwiftUI's always does.
public func TextEditor(text: some BindingConvertible<String>, modifier: Modifier = .empty, keyboardOptions: KeyboardOptions = .Default,
                       findNavigator: Binding<Bool>? = nil, findDisabled: Bool = false, replaceDisabled: Bool = false,
                       file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    let b = text.binding
    let find = remember(file: file, line: line, column: column &+ 5) { FindOptions() }
    find.isPresented = findNavigator; find.replaces = !replaceDisabled
    var style = LocalTypography.current.body
    style.color = LocalColorScheme.current.label
    CompositionLocalProvider(LocalTextFind.provides(findDisabled ? nil : find)) {
        BasicTextField(value: b.wrappedValue, onValueChange: { b.wrappedValue = $0 }, modifier: modifier.fillMaxWidth().heightIn(min: 100).then(KeyboardFollowsElement()),
                       textStyle: style, keyboardOptions: keyboardOptions, singleLine: false, cursorBrush: .solid(currentTint), file: file, line: line, column: column)
    }
}

/// SwiftUI's `EditButton()`: toggles the edit mode binding (Edit / Done).
public func EditButton(isEditing: some BindingConvertible<Bool>) {
    let b = isEditing.binding
    ToolbarButton(b.wrappedValue ? "Done" : "Edit") { b.wrappedValue = !b.value }
}

// MARK: - Materials and glass

/// SwiftUI `Material`. Without a backdrop blur pass the material uses its opaque-ish fallback tint (as with
/// Reduce Transparency), resolved for light/dark.
public enum Material: Equatable {
    case ultraThin, thin, regular, thick, ultraThick, bar
    /// Its curve in the shader (`materialCurves`), as `GlassSpec.tone`.
    func tone(_ dark: Bool) -> Float {
        let n: Float = switch self { case .ultraThin: 0; case .thin: 1; case .regular: 2; case .thick, .ultraThick: 3; case .bar: 4 }
        return 10 + n + (dark ? 5 : 0)
    }
    /// Standard deviation of the backdrop blur, points: fitted to six columns of colour behind SwiftUI's (iOS 26.5, within 3 levels of 255).
    var blur: CGFloat { switch self { case .ultraThin, .bar: 22.5; case .thin, .regular: 30; case .thick, .ultraThick: 48 } }
}

/// SwiftUI's hierarchical foreground styles.
public enum HierarchicalShapeStyle: Equatable { case primary, secondary, tertiary, quaternary }

public extension Modifier {
    /// SwiftUI's `.foregroundStyle(.secondary)` on a `Material`: text and symbols take their color from what is behind the
    /// material (vibrancy). On an opaque background use the label colors.
    __consuming func foregroundStyle(_ style: HierarchicalShapeStyle) -> Modifier {
        guard !UIAccessibility.isReduceTransparencyEnabled else { return self }
        let level = style == .primary ? 0 : style == .secondary ? 1 : 2       // SwiftUI draws quaternary as tertiary here
        let code = (LocalColorScheme.current.isDark ? 29 : 32) + level
        return drawWithContent { s in
            let before = s.recorder.vibrancy
            s.recorder.vibrancy = code
            s.drawContent()
            s.recorder.vibrancy = before
        }
    }
}

public extension Modifier {
    /// SwiftUI's `.background(.regularMaterial, in: shape)`: the backdrop blurred (σ by thickness), saturated and
    /// veiled; Reduce Transparency: the opaque fill.
    __consuming func background(_ material: Material, shape: Shape = .rectangle) -> Modifier {
        let dark = LocalColorScheme.current.isDark
        if UIAccessibility.isReduceTransparencyEnabled {
            return background(dark ? Color(0.11, 0.11, 0.12) : Color(0.97, 0.97, 0.98), shape: shape)
        }
        let tone = material.tone(dark), sigma = material.blur
        return drawBehind { s in
            // `dark` only means the glass's own rim, which a material doesn't have.
            let shape = s.resolved(shape)        // concentric corners, as `glassEffect`
            var g = GlassSpec(rect: .zero, radii: shape.radii(for: s.size), cornerStyle: shape.cornerStyle, blur: sigma, refraction: 0, bezel: 1,
                              tint: Color(0, 0, 0, 0), saturation: 1, highlight: 0, dispersion: 0, dark: true)
            g.tone = tone; g.adaptsToSetting = false
            s.drawGlass(g)
        }
    }

    /// iOS 26 `.glassEffect(in:isInteractive:prominent:)`: Liquid Glass — the backdrop refracted at the rim
    /// (convex bezel), lightly blurred and saturated, with a specular rim and a soft shadow. `interactive`
    /// adds press scale, finger-follow rubber band and a touch-point light (draw-phase only); `prominent`
    /// uses a rich translucent tint and a bright rim instead of an opaque background.
    /// `glassEffect(_:in:)` (GlassEffect.swift) has SwiftUI's signature.
    __consuming func glassEffect(_ shape: Shape, tint: Color? = nil,
                     prominent: Bool = false, interactive: Bool = false) -> Modifier {
        glassEffect(shape, tint: tint, prominent: prominent, interactive: interactive, tone: nil)
    }
}

extension Modifier {
    /// `tone`: the glass adapts to its backdrop; color the label with it.
    __consuming func glassEffect(_ shape: Shape, tint: Color? = nil,
                     prominent: Bool = false, interactive: Bool, tone: GlassTone?, bar: Bool = false) -> Modifier {
        let dark = LocalColorScheme.current.isDark
        let contrast: Float = UIAccessibility.isDarkerSystemColorsEnabled ? 1 : 0
        // A top bar's button has a look that follows what lies under the scroll edge, and its label with it.
        let edge = bar && tint == nil && tone == nil && !Mac.isOn && !TV.isOn ? LocalBarEdgeTone.current : nil
        let barTone = edge.map { rememberGlassTone(edge: $0) }
        if interactive {
            let m = interactiveGlassModifier(self, shape, tint: tint, prominent: prominent, dark: dark,
                                             highContrast: contrast, tone: barTone ?? tone, bar: bar)
            return barTone == nil ? m : m.glassInk(barTone, active: true)
        }
        let veil: Color
        if prominent {
            veil = tint ?? (dark ? Color(0.20, 0.20, 0.22, 0.45) : Color(1, 1, 1, 0.45))
        } else {
            veil = tint.map { $0.copy(alpha: 0.26) } ?? (dark ? Color(1, 1, 1, 0.06) : Color(1, 1, 1, 0.08))
        }
        let rim: Float = prominent ? (dark ? 0.65 : 0.50) : (dark ? 0.14 : 0.11)
        return self.shadow(1, shape: shape, color: Color(0, 0, 0, dark ? 0.16 : 0.04))
            .drawBehind { s in
                let short = min(s.size.width, s.size.height), shape = s.resolved(shape)
                s.drawGlass(GlassSpec(rect: .zero, radii: shape.radii(for: s.size), cornerStyle: shape.cornerStyle,
                                      blur: 1.2, refraction: min(7, short * 0.10), bezel: min(12, short * 0.30),
                                      tint: veil, saturation: 1.30, highlight: rim,
                                      dispersion: 0.05, dark: dark, highContrast: contrast,
                                      rimWidth: 1.1))
            }
    }
}
#endif
