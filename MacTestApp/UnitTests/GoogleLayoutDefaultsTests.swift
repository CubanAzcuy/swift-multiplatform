import XCTest
#if canImport(UIKit)
import UIKit
#else
import SwiftMultiplatformFoundation
#endif
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformMaterial3
@testable import SwiftMultiplatformRuntime

/// Layout, text size and saved state as Compose 1.13.1, on Apple too.
@MainActor
final class GoogleLayoutDefaultsTests: XCTestCase {
    private func run(_ body: (ComposeUiTest) throws -> Void) throws {
        try runComposeUiTest(size: CGSize(width: 300, height: 300)) { try body($0) }
    }

    private func rect(_ t: ComposeUiTest, _ tag: String) throws -> CGRect { try t.onNodeWithTag(tag).getBoundsInRoot() }

    func testSharedTransitionLayoutHandsNoLeastSizeOn() throws {
        var given: Constraints?
        try run { t in
            try t.setContent {
                SharedTransitionLayout(Modifier.size(300, 300)) { _ in
                    Layout(measurePolicy: { scope, _, c in given = c; return scope.layout(10, 10) })
                }
            }
        }
        XCTAssertEqual(given?.minW, 0); XCTAssertEqual(given?.minH, 0)
    }

    #if canImport(UIKit)
    func testTheRootOfAViewHasItsLeastSize() throws {
        var size = CGSize.zero
        let view = try XCTUnwrap(ComposeView(frame: CGRect(x: 0, y: 0, width: 200, height: 200)) {
            Box(Modifier.size(50, 50).onSizeChanged { size = $0 }) {}
        })
        let window = UIWindow(frame: CGRect(x: -10_000, y: 0, width: 200, height: 200))
        window.addSubview(view)
        view.layoutIfNeeded()
        defer { view.disposeComposition(); view.removeFromSuperview() }
        XCTAssertEqual(size, CGSize(width: 200, height: 200))
    }
    #endif

    /// A row is composed before its list takes it in: what a modifier asks of the page when it is attached works there too, in a list in a list
    /// and in the slot of a BoxWithConstraints as well.
    func testARowHearsWhenItComesIntoViewAndLeaves() throws {
        let state = LazyListState()
        var seen: Set<Int> = [], inner: Set<Int> = [], slots: Set<Int> = []
        try run { t in
            try t.setContent {
                LazyColumn(Modifier.size(300, 300).testTag("list"), state: state) { scope in
                    scope.items(count: 40, key: { $0 }) { i in
                        Column(Modifier.size(300, 100).onVisibilityChanged(minFractionVisible: 0) { if $0 { seen.insert(i) } else { seen.remove(i) } }) {
                            LazyRow(Modifier.size(300, 40)) { row in
                                row.items(count: 2, key: { $0 }) { k in
                                    Box(Modifier.size(100, 40).onVisibilityChanged(minFractionVisible: 0) { if k == 0 { if $0 { inner.insert(i) } else { inner.remove(i) } } })
                                }
                            }
                            BoxWithConstraints(Modifier.size(300, 40)) { _ in
                                Box(Modifier.size(100, 40).onVisibilityChanged(minFractionVisible: 0) { if $0 { slots.insert(i) } else { slots.remove(i) } })
                            }
                        }
                    }
                }
            }
            try t.waitForIdle()
            for first in [0, 5, 20, 2] {
                state.requestScrollToItem(first)
                try t.waitForIdle()
                for (name, set) in [("row", seen), ("list in a row", inner), ("slot in a row", slots)] { XCTAssertEqual(set.sorted(), [first, first + 1, first + 2], "\(name) at \(first)") }
            }
        }
        XCTAssertTrue(seen.isEmpty, "gone with the page")
    }

    /// LayoutNode.onDeactivate: a row or a slot kept for reuse lets go of what its modifiers held, and has it again when it is used.
    func testWhatIsKeptForReuseHoldsNothing() throws {
        let state = LazyListState(), wide = mutableStateOf(0)
        let slots = SubcomposeLayoutState(slotReusePolicy: SubcomposeSlotReusePolicy(maxSlotsToRetainForReuse: 2))
        try run { t in
            try t.setContent {
                Column {
                    LazyColumn(Modifier.size(300, 200), state: state) { scope in
                        scope.items(count: 40, key: { $0 }) { i in Box(i == 0 || i == 30 ? Modifier.size(300, 100).keepScreenOn() : Modifier.size(300, 100)) }
                    }
                    SubcomposeLayout(Modifier.size(300, 50), state: slots) { scope, _ in
                        let id = wide.value
                        let shown = scope.subcompose(id) { Box(id == 1 ? Modifier.size(10, 10) : Modifier.size(10, 10).keepScreenOn()) }.map { $0.measure(Constraints(maxW: 300, maxH: 50)) }
                        return scope.layout(300, 50) { _ in for x in shown { x.place(x: 0, y: 0) } }
                    }
                }
            }
            try t.waitForIdle()
            let view = try XCTUnwrap(t.view)
            XCTAssertEqual(view.keepScreenOnCount, 2)
            state.requestScrollToItem(10); try t.waitForIdle()
            XCTAssertEqual(view.keepScreenOnCount, 1, "the first row is gone")
            state.requestScrollToItem(30); try t.waitForIdle()
            XCTAssertEqual(view.keepScreenOnCount, 2, "another that holds it")
            wide.value = 1; try t.waitForIdle()
            XCTAssertEqual(view.keepScreenOnCount, 1, "the slot is another")
            wide.value = 2; try t.waitForIdle()
            XCTAssertEqual(view.keepScreenOnCount, 2)
            state.requestScrollToItem(0); try t.waitForIdle()
            XCTAssertEqual(view.keepScreenOnCount, 2)
        }
    }

    /// A row taken from the pool for one that is composed ahead, and then not wanted: it holds nothing there again.
    func testAPrefetchGivenUpHoldsNothing() throws {
        let state = LazyListState()
        try run { t in
            try t.setContent {
                LazyColumn(Modifier.size(300, 200).testTag("list"), state: state) { scope in
                    scope.items(count: 40, key: { $0 }) { i in Box(i < 4 ? Modifier.size(300, 100).keepScreenOn() : Modifier.size(300, 100)) }
                }
            }
            try t.waitForIdle()
            let view = try XCTUnwrap(t.view)
            XCTAssertGreaterThan(view.keepScreenOnCount, 0)
            state.requestScrollToItem(20); try t.waitForIdle()
            XCTAssertEqual(view.keepScreenOnCount, 0)
            let host = try XCTUnwrap(state.node?.lazyHost)
            for index in [30, 31, 32, 33] {
                let ahead = try XCTUnwrap(host.startPrecomposition(index, AnyHashable(index)))
                ahead.compose { false }
                ahead.dispose()
                XCTAssertEqual(view.keepScreenOnCount, 0, "\(index)")
            }
        }
    }

    func testPlaceRelativeInAParentWithoutWidthIsNotMirrored() throws {
        var x: CGFloat = 0, anchor: CGFloat = 0
        try run { t in
            try t.setContent {
                CompositionLocalProvider(LocalLayoutDirection.provides(.rtl)) {
                    Box(Modifier.size(100, 100)) {
                        Box(Modifier.onGloballyPositioned { anchor = $0.positionInRoot.x }.layout { m, c in
                            let p = m.measure(c)
                            return layout(0, p.height) { _ in p.placeRelative(x: 5, y: 0) }
                        }) {
                            Box(Modifier.size(20, 20).onGloballyPositioned { x = $0.positionInRoot.x }) {}
                        }
                    }
                }
            }
        }
        XCTAssertEqual(x - anchor, 5, accuracy: 0.5, "mirrored it would be at -25")
    }

    func testRowGivesAChildWhatTheOnesBeforeLeft() throws {
        var widths: [CGFloat] = []
        try run { t in
            try t.setContent {
                Row(Modifier.width(100), spacing: 10) {
                    Box(Modifier.width(80).height(10).onSizeChanged { widths.append($0.width) }) {}
                    Box(Modifier.width(80).height(10).onSizeChanged { widths.append($0.width) }) {}
                }
            }
        }
        XCTAssertEqual(widths, [80, 10])
    }

    func testAWeightedChildThatDoesNotFillLeavesTheRowSmaller() throws {
        var width: CGFloat = 0
        try run { t in
            try t.setContent {
                Box {
                    Row(Modifier.onSizeChanged { width = $0.width }) {
                        Box(Modifier.weight(1, fill: false).size(40, 10)) {}
                    }
                }
            }
        }
        XCTAssertEqual(width, 40)
    }

    /// AbstractComposeView's content: values of the view that arrive after the first composition run only what reads them.
    func testAPageIsBuiltOnceAtTheStart() throws {
        var runs = 0
        // The locals that run the whole page when they change (static ones), as each run saw them.
        var densities: [Density] = [], directions: [LayoutDirection] = []
        #if canImport(UIKit)
        var schemes: [ColorScheme] = [], types: [Typography] = []
        #endif
        try run { t in
            try t.setContent {
                runs += 1
                densities.append(LocalDensity.current); directions.append(LocalLayoutDirection.current)
                #if canImport(UIKit)
                schemes.append(LocalColorScheme.current); types.append(LocalTypography.current)
                #endif
                Box(Modifier.size(10, 10)) {}
            }
            try t.waitForIdle()
        }
        var changed = "density \(densities), direction \(directions)"
        #if canImport(UIKit)
        changed += ", colors changed: \(schemes.first != schemes.last) (tint \(schemes.map(\.tint))), typography changed: \(types.first != types.last)"
        #endif
        XCTAssertEqual(runs, 1, changed)
    }

    #if canImport(UIKit)
    /// Another configuration of the window runs what reads it, and not the page around that.
    @available(iOS 17, tvOS 17, *)
    func testAnotherConfigurationRunsOnlyWhatReadsIt() throws {
        var runs = 0, readings = 0
        let page = {
            runs += 1
            Restartable { _ = LocalConfiguration.current; _ = LocalWindowInfo.current; readings += 1 }
        }
        try run { t in
            try t.setContent(page)
            let view = try XCTUnwrap(t.view), before = (runs, readings)
            view.traitOverrides.horizontalSizeClass = .regular
            view.updateTraitsIfNeeded()
            try t.waitForIdle()
            XCTAssertGreaterThan(readings, before.1, "the reader heard of it")
            XCTAssertEqual(runs, before.0, "the page did not run again")
        }
    }
    #endif

    /// What the parent reads from a child is looked at again when only that changes, also beside a new color or size.
    func testAChangeOfParentDataIsSeenByTheParent() throws {
        let step = mutableStateOf(0)
        try run { t in
            try t.setContent {
                let n = step.value
                Column {
                    Row(Modifier.size(200, 20)) {
                        Box(Modifier.background(n > 1 ? .red : .blue).weight(n > 0 ? 3 : 1).testTag("weighted")) {}
                        Box(Modifier.weight(1).testTag("other")) {}
                    }
                    Box(Modifier.size(200, 100)) {
                        Box(Modifier.align(n > 2 ? .bottomEnd : .topStart).size(n > 3 ? 20 : 10, 10).testTag("aligned")) {}
                    }
                }
            }
            try t.waitForIdle()
            XCTAssertEqual(try rect(t, "weighted").width, 100); XCTAssertEqual(try rect(t, "aligned").minX, 0)
            step.value = 1; try t.waitForIdle()
            XCTAssertEqual(try rect(t, "weighted").width, 150); XCTAssertEqual(try rect(t, "other").minX, 150)
            step.value = 2; try t.waitForIdle()
            XCTAssertEqual(try rect(t, "weighted").width, 150, "a new color leaves the sizes")
            step.value = 3; try t.waitForIdle()
            XCTAssertEqual(try rect(t, "aligned").minX, 190); XCTAssertEqual(try rect(t, "aligned").maxY, 120)
            step.value = 4; try t.waitForIdle()
            XCTAssertEqual(try rect(t, "aligned").minX, 180)
        }
    }

    func testSpacingIsOnWholePixels() {
        let px = PixelGrid.scale
        XCTAssertEqual(Arrangement.spacedBy(7.4).pixelSpacing, (7.4 * px).rounded() / px, accuracy: 1e-6)
        XCTAssertEqual(flowSpacing(.spacedBy(7.4)), (7.4 * px).rounded(.up) / px, accuracy: 1e-6)
        XCTAssertEqual(Arrangement.exactly(7.4).pixelSpacing, 7.4)
    }

    func testHoverableKeepsTheTouchFromWhatIsBehind() throws {
        var taps = 0
        try run { t in
            try t.setContent {
                Box(Modifier.size(100, 100)) {
                    Box(Modifier.size(100, 100).clickable { taps += 1 }) {}
                    Box(Modifier.size(100, 100).hoverable(MutableInteractionSource()).testTag("cover")) {}
                }
            }
            try t.onNodeWithTag("cover").performTouchInput { $0.click() }
        }
        XCTAssertEqual(taps, 0)
    }

    func testWhatCountsAsAMistakeInConstraints() {
        XCTAssertTrue(Constraints.isValid(0, .infinity, 0, 0))
        XCTAssertTrue(Constraints.isValid(.nan, 10, 0, .nan))
        XCTAssertTrue(Constraints.isValid(10.000001, 10, 0, 10))       // rounding left over
        XCTAssertFalse(Constraints.isValid(20, 10, 0, 10))
        XCTAssertFalse(Constraints.isValid(0, 10, -5, 10))
    }

    func testAScreenThatScrollsSaysHowTallItWouldLikeToBe() throws {
        #if canImport(UIKit)
        let view = try XCTUnwrap(ComposeView(frame: .zero) {
            Column(Modifier.verticalScroll(rememberScrollState())) { Box(Modifier.size(50, 40)) {} }
        })
        defer { view.disposeComposition() }
        XCTAssertEqual(view.measureContent(width: 100, height: nil).height, 40)
        #endif
    }

    func testAnEnumIsLeftOutAndAClassIsNot() {
        enum Choice { case one }
        final class Thing {}
        XCTAssertTrue(SavedValue.serializableInCompose(Choice.one))
        XCTAssertTrue(SavedValue.serializableInCompose([Choice.one]))
        XCTAssertTrue(SavedValue.serializableInCompose(Set([1, 2])))
        XCTAssertTrue(SavedValue.serializableInCompose(Optional<Choice>.none as Any))
        XCTAssertFalse(SavedValue.serializableInCompose(Thing()))
        XCTAssertFalse(SavedValue.serializableInCompose([Thing()]))
    }

    func testSpFollowTheTextSizeAndPointsDoNot() {
        XCTAssertEqual(Density(density: 1, fontScale: 1.5).toDp(.sp(20)), 26)
        #if canImport(UIKit)        // Android and Linux size the text when it is laid out, not in its style
        let sp = TextStyle(fontSize: .sp(20), lineHeight: .sp(24))
        XCTAssertEqual(sp.atTextSize(1), sp)
        XCTAssertEqual(sp.atTextSize(1.5).size, 26)          // FontScaleConverterFactory's table: large text grows less
        XCTAssertEqual(sp.atTextSize(1.5).lineHeight.value, 24 * 1.3, accuracy: 0.001)      // in proportion to the text
        XCTAssertEqual(sp.atTextSize(1.5).atTextSize(1.5).size, 26)          // once
        XCTAssertEqual(TextStyle(size: 20).atTextSize(1.5).size, 20)
        XCTAssertEqual(TextStyle(size: 20).copy(fontSize: .sp(10)).atTextSize(2).size, 20)
        XCTAssertEqual(TextStyle(size: 20).merge(TextStyle(fontSize: .sp(10))).atTextSize(2).size, 20)
        #endif
    }

    /// `LocalDensity` with a font scale of the app's own: explicit sizes and the theme's styles grow with it, as sp do in Compose.
    @MainActor func testTextFollowsTheAppsOwnFontScale() throws {
        #if canImport(UIKit)
        try runComposeUiTest(size: CGSize(width: 300, height: 300)) { t in
            let scale = mutableStateOf(CGFloat(1))
            var seen: [String: CGFloat] = [:]
            let body = Typography.default.body.size           // 17 on an iPhone, 13 on the Mac
            try t.setContent {
                let d = LocalDensity.current
                CompositionLocalProvider(LocalDensity.provides(Density(density: d.density, fontScale: d.fontScale * scale.value))) {
                    Column {
                        Text("a", size: 17, onTextLayout: { seen["size"] = $0.layoutInput.style.size })
                        Text("a", fontSize: .sp(17), onTextLayout: { seen["sp"] = $0.layoutInput.style.size })
                        Text("a", onTextLayout: { seen["body"] = $0.layoutInput.style.size })
                        Text("a", size: body, onTextLayout: { seen["body size"] = $0.layoutInput.style.size })
                    }
                }
            }
            let before = seen
            scale.value = 2
            try t.waitForIdle()
            for (k, same) in [("size", "size"), ("sp", "size"), ("body", "body size")] {
                XCTAssertGreaterThan(try XCTUnwrap(seen[k]), try XCTUnwrap(before[k]) * 1.5, k)
                XCTAssertEqual(try XCTUnwrap(seen[k]), try XCTUnwrap(seen[same]), accuracy: 0.01, k)
            }
        }
        #endif
    }

    func testATypographySizeIsNotScaledTwice() {
        #if canImport(UIKit)
        let body = Typography.resolve(UITraitCollection(preferredContentSizeCategory: .extraExtraLarge)).body
        let plain = Typography.default.body.size              // 17 on an iPhone, 13 on the Mac
        let scale = body.size / plain
        XCTAssertEqual(body.atTextSize(scale).size, body.size)
        XCTAssertEqual(body.fontSize.value, plain, accuracy: 0.01)
        // Plain sp take Google's curve instead of Apple's.
        XCTAssertEqual(TextStyle(fontSize: .sp(17)).atTextSize(scale).size, Density(density: 1, fontScale: scale).toDp(.sp(17)), accuracy: 0.01)
        #endif
    }

    func testAViewHasAnIntrinsicSizeOnlyUnderAutoLayout() throws {
        #if canImport(UIKit)
        let view = try XCTUnwrap(ComposeView(frame: .zero) { Box(Modifier.size(50, 40)) {} })
        defer { view.disposeComposition() }
        XCTAssertEqual(view.intrinsicContentSize.height, UIView.noIntrinsicMetric)
        view.translatesAutoresizingMaskIntoConstraints = false
        XCTAssertEqual(view.intrinsicContentSize, CGSize(width: 50, height: 40))
        #endif
    }

    func testALazyListHasNoIntrinsicHeight() throws {
        #if canImport(UIKit)
        let view = try XCTUnwrap(ComposeView(frame: .zero) { LazyColumn { s in s.items(count: 1000) { _ in Box(Modifier.size(50, 40)) {} } } })
        defer { view.disposeComposition() }
        view.translatesAutoresizingMaskIntoConstraints = false
        XCTAssertEqual(view.intrinsicContentSize.height, UIView.noIntrinsicMetric)
        #endif
    }

    /// A view held at all its edges is as big as its screen: it isn't measured for a size nobody uses. One edge less, and it is.
    func testAViewThatFillsItsScreenIsNotAskedForItsSize() throws {
        #if canImport(UIKit)
        let measured = Ref(0)
        let view = try XCTUnwrap(ComposeView(frame: .zero) {
            Layout { (scope: MeasureScope, _: [Measurable], c: Constraints) in
                measured.value += 1
                return scope.layout(min(50, c.maxW), min(40, c.maxH)) { _ in }
            }
        })
        defer { view.disposeComposition() }
        let controller = UIViewController(), window = UIWindow(frame: CGRect(x: 0, y: 0, width: 200, height: 300))
        window.rootViewController = controller
        window.isHidden = false
        defer { window.isHidden = true }
        view.translatesAutoresizingMaskIntoConstraints = false
        controller.view.addSubview(view)
        let bottom = view.bottomAnchor.constraint(equalTo: controller.view.bottomAnchor)
        NSLayoutConstraint.activate([view.topAnchor.constraint(equalTo: controller.view.safeAreaLayoutGuide.topAnchor), bottom,
                                     view.leadingAnchor.constraint(equalTo: controller.view.leadingAnchor),
                                     view.trailingAnchor.constraint(equalTo: controller.view.trailingAnchor)])
        window.layoutIfNeeded()
        measured.value = 0
        XCTAssertEqual(view.intrinsicContentSize.height, UIView.noIntrinsicMetric)
        XCTAssertEqual(measured.value, 0)
        bottom.isActive = false
        window.setNeedsLayout(); view.setNeedsLayout(); window.layoutIfNeeded()
        XCTAssertEqual(view.intrinsicContentSize.height, 40)
        XCTAssertEqual(view.bounds.height, 40, accuracy: 0.5)
        #endif
    }

    /// Auto Layout asks a view for its size between two moves of the finger: a list in it still scrolls on.
    func testAskingForTheSizeLeavesAScrolledListAlone() throws {
        #if canImport(UIKit)
        let state = LazyListState()
        let view = try XCTUnwrap(ComposeView(frame: CGRect(x: 0, y: 0, width: 200, height: 300)) {
            Column(Modifier.fillMaxSize()) {
                Box(Modifier.size(200, 100)) {}
                LazyColumn(Modifier.fillMaxWidth().weight(1), state: state) { s in
                    s.stickyHeader { Box(Modifier.size(50, 30)) {} }
                    s.items(count: 100) { _ in Box(Modifier.size(50, 40)) {} }
                }
            }
        })
        defer { view.disposeComposition() }
        view.translatesAutoresizingMaskIntoConstraints = false
        view.manualFrames = true
        view.runTestFrame(nanos: 16_000_000)
        XCTAssertTrue(state.canScrollForward)
        let shown = state.layoutInfo.visibleItemsInfo.count
        XCTAssertGreaterThan(shown, 3)
        _ = view.intrinsicContentSize
        XCTAssertTrue(state.canScrollForward, "the list took itself for scrolled to the end")
        XCTAssertEqual(state.layoutInfo.visibleItemsInfo.count, shown)
        XCTAssertEqual(state.dispatchRawDelta(55), 55)
        view.runTestFrame(nanos: 32_000_000)
        _ = view.intrinsicContentSize
        XCTAssertEqual(state.dispatchRawDelta(55), 55)
        view.runTestFrame(nanos: 48_000_000)
        // A finger that lands before the next frame finds what is on the screen, not what was measured to say a size.
        let place = CGPoint(x: 20, y: 250)
        XCTAssertFalse(view.rootNode.scrollChain(at: place, vertical: true).isEmpty)
        _ = view.intrinsicContentSize
        XCTAssertTrue(view.measuredForSize)
        view.layoutBeforeInput()
        XCTAssertFalse(view.measuredForSize)
        XCTAssertFalse(view.rootNode.scrollChain(at: place, vertical: true).isEmpty)
        #endif
    }

    func testWhatIsCoveredIsNoElementForVoiceOver() throws {
        #if canImport(UIKit)
        try run { t in
            let away = mutableStateOf(false)
            try t.setContent {
                Box(Modifier.size(200, 200)) {
                    Box(Modifier.size(50, 50).semantics { $0.contentDescription = "under" }) {}
                    Box(Modifier.offset(x: away.value ? 100 : 0).size(80, 80).clickable {}.semantics { $0.contentDescription = "over" }) {}
                }
            }
            func isElement(_ label: String) -> Bool? {
                (t.view?.accessibilityElements as? [NSObject])?.first { $0.accessibilityLabel == label }?.isAccessibilityElement
            }
            XCTAssertEqual(isElement("under"), false)
            XCTAssertEqual(isElement("over"), true)
            let bridge = try XCTUnwrap(t.view?.accessibilityBridge)
            bridge.coverMayHaveChanged()                       // what it is now
            XCTAssertFalse(bridge.coverMayHaveChanged())
            away.value = true
            try t.waitForIdle()
            XCTAssertTrue(bridge.coverMayHaveChanged(), "a move alone uncovered it")
            XCTAssertEqual(isElement("under"), true)
        }
        #endif
    }

    /// Measuring a subcomposed Measurable once in each run of the policy stops nothing, however often the policy runs.
    func testSubcomposedContentIsMeasuredOnceInEachRun() throws {
        let wide = mutableStateOf(50.0 as CGFloat)
        var runs = 0
        try run { t in
            try t.setContent {
                SubcomposeLayout { scope, c in
                    runs += 1
                    let p = scope.subcompose(0) { Box(Modifier.size(10, 10)) {} }.map { $0.measure(c.loosened) }
                    return scope.layout(wide.value, 10) { _ in for x in p { x.place(x: 0, y: 0) } }
                }
            }
            try t.waitForIdle()
            let first = runs
            wide.value = 60
            try t.waitForIdle()
            XCTAssertGreaterThan(runs, first, "the policy ran again")
        }
    }
}
