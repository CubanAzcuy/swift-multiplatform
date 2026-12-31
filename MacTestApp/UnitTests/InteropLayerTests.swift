import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformMaterial3

/// UIKit inside Compose at different layers: native views behind Compose (split mode: transparent hole, Compose
/// drawn above), on top (default), stacked by Compose draw order / zIndex, inside Popups, and touch routing for
/// each layer.
@MainActor
final class InteropLayerTests: XCTestCase {
    private func native(_ color: UIColor, _ tag: String) -> UIView {
        let v = UIView(); v.backgroundColor = color; v.accessibilityIdentifier = tag; return v
    }

    private func container(_ view: ComposeView, _ tag: String) -> InteropContainerView? {
        view.interopContainers.first { $0.subviews.first?.accessibilityIdentifier == tag }
    }

    private func index(_ view: ComposeView, _ v: UIView?) -> Int { v.flatMap { x in view.subviews.firstIndex { $0 === x } } ?? -1 }

    /// RGBA (0…255) at a point (view coordinates) of a capture.
    private func rgba(_ img: CGImage, _ p: CGPoint, viewWidth: CGFloat) -> [Int] {
        let s = CGFloat(img.width) / viewWidth
        var px = [UInt8](repeating: 0, count: 4)
        let ctx = CGContext(data: &px, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.draw(img, in: CGRect(x: -(p.x * s).rounded(.down), y: -(CGFloat(img.height) - 1 - (p.y * s).rounded(.down)),
                                 width: CGFloat(img.width), height: CGFloat(img.height)))
        return px.map(Int.init)
    }

    /// Navigation push: a native view on the incoming page slides with it (graphicsLayer translation), and
    /// one on the page underneath is cut where the incoming page covers it instead of floating above it.
    func testNativeViewsFollowNavigationTransition() throws {
        let nav = NavigationController()
        try runComposeUiTest(size: CGSize(width: 400, height: 600)) { t in
            try t.setContent {
                NavigationStack(controller: nav) {
                    UIKitView(factory: { self.native(.blue, "under") }, modifier: Modifier.offset(x: 250, y: 200).size(100, 40))
                }
            }
            let view = try XCTUnwrap(t.view)
            t.mainClock.autoAdvance = false
            t.mainClock.advanceTimeBy(500)
            view.runTestFrame(nanos: 1_000_000_000, sendClock: false, draw: true)
            let under = try XCTUnwrap(container(view, "under"))
            let restX = under.frame.minX
            XCTAssertFalse(under.isHidden)
            nav.push {
                UIKitView(factory: { self.native(.red, "incoming") }, modifier: Modifier.offset(x: 20, y: 300).size(100, 40))
            }
            // Partway through the push.
            var nanos: Int64 = 1_000_000_000
            var sawIncomingSliding = false, sawUnderCut = false
            for _ in 0..<40 {
                nanos += 16_666_667
                t.mainClock.advanceTimeByFrame()
                view.runTestFrame(nanos: nanos, sendClock: false, draw: true)
                let p = CGFloat(nav.progress.value)
                guard p > 0.15, p < 0.85, let inc = container(view, "incoming"), !inc.isHidden else { continue }
                let edge = 400 * (1 - p)                       // the incoming page's leading edge
                if let nv = inc.subviews.first {
                    let x = inc.convert(nv.frame, to: view).minX
                    if abs(x - (edge + 20)) < 3 { sawIncomingSliding = true }
                }
                if under.isHidden || under.frame.maxX <= edge + 1 { sawUnderCut = true }
                else { XCTFail("native view of the covered page floats over the incoming page: \(under.frame) edge \(edge)") ; break }
            }
            XCTAssertTrue(sawIncomingSliding, "the incoming page's native view moves with the page")
            XCTAssertTrue(sawUnderCut)
            t.mainClock.advanceTimeBy(2000)
            view.runTestFrame(nanos: nanos + 1, sendClock: false, draw: true)
            let inc = try XCTUnwrap(container(view, "incoming"))
            XCTAssertEqual(inc.convert(inc.subviews[0].frame, to: view).minX, 20, accuracy: 1, "settled at its layout position")
            XCTAssertTrue(container(view, "under")?.isHidden ?? true, "covered page's native view hidden after the push")
            _ = restX
        }
    }

    /// Writes frames of a push to the scratch folder (MC_CAPTURE_DIR) for visual review.
    func testCaptureNavigationPushFrames() throws {
        // Writes pictures to look at, and checks nothing: only on request.
        guard let dir = ProcessInfo.processInfo.environment["MC_CAPTURE_DIR"] else { throw XCTSkip("pictures only on request (MC_CAPTURE_DIR)") }
        try FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
        let nav = NavigationController()
        try runComposeUiTest(size: CGSize(width: 402, height: 500)) { t in
            try t.setContent {
                NavigationStack(controller: nav) {
                    NavigationTitle("Settings")
                    List { Section { NavigationLink("General") { NavigationTitle("General", displayMode: .inline); Text("General page") } } }
                }
            }
            let view = try XCTUnwrap(t.view)
            t.mainClock.autoAdvance = false
            t.mainClock.advanceTimeBy(500)
            try t.onNodeWithText("General").performClick()
            for f in 0..<12 {
                t.mainClock.advanceTimeByFrame(); t.mainClock.advanceTimeByFrame()
                view.runTestFrame(nanos: Int64(2_000_000_000 + f * 33_333_333), sendClock: false, draw: true)
                let img = try XCTUnwrap(view.captureImage())
                do {
                    let url = URL(fileURLWithPath: "\(dir)/push_\(String(format: "%02d", f))_p\(Int(nav.progress.value * 100)).png")
                    try XCTUnwrap(UIImage(cgImage: img).pngData()).write(to: url)
                }
            }
        }
    }

    func testBehindPlacementCutsHoleAndComposeDrawsAbove() throws {
        var badgeTaps = 0, parentTaps = 0
        try runComposeUiTest(size: CGSize(width: 300, height: 300)) { t in
            try t.setContent {
                Box(Modifier.fillMaxSize().background(Color(1, 0, 0)).clickable { parentTaps += 1 }) {
                    UIKitView(factory: { self.native(.blue, "video") }, modifier: Modifier.offset(x: 50, y: 50).size(100, 100),
                              properties: UIKitInteropProperties(placedAsOverlay: false))
                    // A Compose control over the native view (drawn after it: above).
                    Box(Modifier.offset(x: 100, y: 100).size(100, 100).background(Color(0, 1, 0)).clickable { badgeTaps += 1 }) {}
                }
            }
            let view = try XCTUnwrap(t.view)
            view.runTestFrame(nanos: 5_000_000_000, sendClock: false, draw: true)
            let host = try XCTUnwrap(view.contentHost, "behind-placed native view: split mode")
            let video = try XCTUnwrap(container(view, "video"))
            XCTAssertLessThan(index(view, video), index(view, host), "native view under Compose's layer")
            XCTAssertGreaterThan(view.lastContentHostCommands, 0)

            let img = try XCTUnwrap(view.captureContentHostImage())
            let hole = rgba(img, CGPoint(x: 75, y: 75), viewWidth: 300)
            XCTAssertEqual(hole[3], 0, "transparent hole where the native view shows: \(hole)")
            let over = rgba(img, CGPoint(x: 125, y: 125), viewWidth: 300)
            XCTAssertEqual(over[3], 255); XCTAssertGreaterThan(over[1], 200); XCTAssertLessThan(over[0], 40)
            let bg = rgba(img, CGPoint(x: 20, y: 20), viewWidth: 300)
            XCTAssertEqual(bg[3], 255); XCTAssertGreaterThan(bg[0], 200)

            // Touch routing: the native view where nothing Compose is above it (an ancestor's clickable
            // doesn't count); the Compose control where it covers the native view.
            let nv = try XCTUnwrap(video.subviews.first)
            XCTAssertTrue(view.hitTest(CGPoint(x: 75, y: 75), with: nil)?.isDescendant(of: nv) == true)
            XCTAssertTrue(view.hitTest(CGPoint(x: 125, y: 125), with: nil) === view)
            try t.onRoot().performTouchInput { $0.click(CGPoint(x: 125, y: 125)) }
            try t.waitForIdle()
            XCTAssertEqual([badgeTaps, parentTaps], [1, 0], "the control over the native view gets the click")
            try t.onRoot().performTouchInput { $0.click(CGPoint(x: 20, y: 20)) }
            try t.waitForIdle()
            XCTAssertEqual([badgeTaps, parentTaps], [1, 1])
        }
    }

    func testStackingFollowsDrawOrderAndZIndex() throws {
        let aOnTop = mutableStateOf(false)
        try runComposeUiTest(size: CGSize(width: 300, height: 300)) { t in
            try t.setContent {
                Box(Modifier.fillMaxSize()) {
                    UIKitView(factory: { self.native(.red, "a") },
                              modifier: Modifier.zIndex(aOnTop.value ? 1 : 0).size(150, 150))
                    UIKitView(factory: { self.native(.blue, "b") }, modifier: Modifier.offset(x: 50, y: 50).size(150, 150))
                }
            }
            let view = try XCTUnwrap(t.view)
            view.runTestFrame(nanos: 5_000_000_000, sendClock: false, draw: true)
            XCTAssertLessThan(index(view, container(view, "a")), index(view, container(view, "b")), "placement order")
            XCTAssertTrue(view.hitTest(CGPoint(x: 100, y: 100), with: nil)?.accessibilityIdentifier == "b")
            aOnTop.value = true
            try t.waitForIdle()
            view.runTestFrame(nanos: 6_000_000_000, sendClock: false, draw: true)
            XCTAssertGreaterThan(index(view, container(view, "a")), index(view, container(view, "b")), "zIndex raises A")
            XCTAssertTrue(view.hitTest(CGPoint(x: 100, y: 100), with: nil)?.accessibilityIdentifier == "a")
            XCTAssertNil(view.contentHost, "all on top: no split mode")
        }
    }

    func testAllLayersTogether() throws {
        let showPopup = mutableStateOf(false)
        try runComposeUiTest(size: CGSize(width: 300, height: 300)) { t in
            try t.setContent {
                Box(Modifier.fillMaxSize()) {
                    UIKitView(factory: { self.native(.blue, "behind") }, modifier: Modifier.size(200, 200),
                              properties: UIKitInteropProperties(placedAsOverlay: false))
                    UIKitView(factory: { self.native(.orange, "top") }, modifier: Modifier.offset(x: 150, y: 150).size(100, 100))
                    if showPopup.value {
                        Popup(offset: CGPoint(x: 20, y: 200)) {
                            Column(Modifier.background(Color(0.2, 0.2, 0.2)).padding(8)) {
                                UIKitView(factory: { self.native(.green, "inPopup") }, modifier: Modifier.size(60, 40))
                            }
                        }
                    }
                }
            }
            let view = try XCTUnwrap(t.view)
            view.runTestFrame(nanos: 5_000_000_000, sendClock: false, draw: true)
            showPopup.value = true
            try t.waitForIdle()
            view.runTestFrame(nanos: 6_000_000_000, sendClock: false, draw: true)
            view.runTestFrame(nanos: 6_100_000_000, sendClock: false, draw: true)
            let order = [index(view, container(view, "behind")), index(view, view.contentHost), index(view, container(view, "top")),
                         index(view, view.overlayHost), index(view, container(view, "inPopup"))]
            XCTAssertFalse(order.contains(-1), "every layer present: \(order)")
            XCTAssertEqual(order, order.sorted(), "behind < content host < on top < overlay host < native in popup")

            showPopup.value = false
            try t.waitForIdle()
            view.runTestFrame(nanos: 7_000_000_000, sendClock: false, draw: true)
            XCTAssertNil(view.overlayHost)
            XCTAssertNil(container(view, "inPopup"), "released with the popup")
            XCTAssertNotNil(view.contentHost)
        }
    }

    /// Under the content host the view's own layer only shows the background: rendered once, and again when that changes.
    func testOwnLayerIsNotRenderedAgainWhileSplit() throws {
        try runComposeUiTest(size: CGSize(width: 200, height: 200)) { t in
            try t.setContent {
                UIKitView(factory: { self.native(.blue, "v") }, modifier: Modifier.size(100, 100),
                          properties: UIKitInteropProperties(placedAsOverlay: false))
            }
            let view = try XCTUnwrap(t.view)
            @MainActor func draw(_ nanos: Int64) { view.onDrawRequested(); view.runTestFrame(nanos: nanos, sendClock: false, draw: true) }
            draw(5_000_000_000); draw(5_100_000_000)
            let renders = view.ownLayerRenders, frames = view.renderedFrameCount
            for i in 0..<5 { draw(6_000_000_000 + Int64(i) * 100_000_000) }
            XCTAssertEqual(view.ownLayerRenders, renders, "background rendered again though nothing about it changed")
            XCTAssertGreaterThan(view.renderedFrameCount, frames, "the content layer's frames still count")
            view.frame = CGRect(x: 0, y: 0, width: 180, height: 200)
            view.layoutIfNeeded()
            draw(7_000_000_000)
            XCTAssertGreaterThan(view.ownLayerRenders, renders, "a new size is drawn")
        }
    }

    func testSplitModeEndsWhenBehindViewLeaves() throws {
        let show = mutableStateOf(true)
        try runComposeUiTest(size: CGSize(width: 200, height: 200)) { t in
            try t.setContent {
                if show.value {
                    UIKitView(factory: { self.native(.blue, "v") }, modifier: Modifier.size(100, 100),
                              properties: UIKitInteropProperties(placedAsOverlay: false))
                }
            }
            let view = try XCTUnwrap(t.view)
            view.runTestFrame(nanos: 5_000_000_000, sendClock: false, draw: true)
            XCTAssertNotNil(view.contentHost)
            show.value = false
            try t.waitForIdle()
            view.runTestFrame(nanos: 6_000_000_000, sendClock: false, draw: true)
            XCTAssertNil(view.contentHost, "back to one layer")
        }
    }

    func testNativeViewScrollsAndClipsWithCompose() throws {
        let scroll = ScrollState(initial: 0)
        try runComposeUiTest(size: CGSize(width: 200, height: 200)) { t in
            try t.setContent {
                Column(Modifier.fillMaxSize().verticalScroll(scroll)) {
                    Box(Modifier.height(150).fillMaxWidth()) {}
                    UIKitView(factory: { self.native(.blue, "v") }, modifier: Modifier.size(100, 100))
                    Box(Modifier.height(400).fillMaxWidth()) {}
                }
            }
            let view = try XCTUnwrap(t.view)
            let c = try XCTUnwrap(container(view, "v"))
            // What is visible: the native view inside its clipping container (which may extend an overflow
            // margin around the element, but never past the scroll viewport).
            @MainActor func visible() -> CGRect {
                let native = c.subviews[0]
                return c.convert(native.frame, to: view).intersection(c.frame)
            }
            XCTAssertEqual(visible(), CGRect(x: 0, y: 150, width: 100, height: 50), "clipped to the viewport")
            XCTAssertLessThanOrEqual(c.frame.maxY, 200, "the overflow margin never extends past the viewport")
            _ = scroll.dispatchRawDelta(100)
            try t.waitForIdle()
            XCTAssertEqual(visible(), CGRect(x: 0, y: 50, width: 100, height: 100), "moves with the scroll")
            XCTAssertEqual(c.frame, CGRect(x: 0, y: 26, width: 124, height: 148), "room for native overflow (glass thumbs)")
            _ = scroll.dispatchRawDelta(200)
            try t.waitForIdle()
            XCTAssertTrue(c.isHidden, "scrolled out")
        }
    }

    /// iPad: a UISwitch / UISlider inside a scrolling Compose screen keeps its touches (the scroll pan must
    /// not receive them, or it cancels the control's tracking), while a plain native view still scrolls.
    func testNativeControlsKeepTouchesFromScrollPan() throws {
        try runComposeUiTest(size: CGSize(width: 300, height: 400)) { t in
            try t.setContent {
                Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState())) {
                    UIKitView(factory: { () -> UISwitch in let s = UISwitch(); s.accessibilityIdentifier = "switch"; return s },
                              modifier: Modifier.size(63, 31))
                    UIKitView(factory: { self.native(.blue, "plain") }, modifier: Modifier.size(100, 100))
                    Box(Modifier.height(1200)) {}
                }
            }
            let view = try XCTUnwrap(t.view)
            view.runTestFrame(nanos: 5_000_000_000, sendClock: false, draw: true)
            let sw = try XCTUnwrap(container(view, "switch")?.subviews.first)
            let inner = sw.subviews.first ?? sw
            XCTAssertTrue(view.nativeKeepsDrag(sw, horizontal: true, held: 0.05))
            XCTAssertFalse(view.nativeKeepsDrag(sw, horizontal: false, held: 0.05), "a quick swipe up scrolls the page")
            XCTAssertTrue(view.nativeKeepsDrag(sw, horizontal: false, held: 0.3), "held first: the switch has it")
            XCTAssertTrue(view.nativeKeepsDrag(inner, horizontal: true, held: 0.05), "touch on the switch's internal views")
            let plain = try XCTUnwrap(container(view, "plain")?.subviews.first)
            XCTAssertFalse(view.nativeKeepsDrag(plain, horizontal: true, held: 0.3), "plain native views still scroll with Compose")
            XCTAssertFalse(view.nativeKeepsDrag(view, horizontal: true, held: 0.3))
        }
    }

    /// A date picker's button has a pan recognizer inside: a swipe that starts on it still scrolls the page (the page was dead there).
    func testASwipeFromADatePickerScrollsThePage() throws {
        #if targetEnvironment(macCatalyst)
        throw XCTSkip("the Mac's date picker has no buttons inside")
        #endif
        try runComposeUiTest(size: CGSize(width: 300, height: 500)) { t in
            try t.setContent {
                Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState())) {
                    UIKitView(factory: { () -> UIDatePicker in
                        let p = UIDatePicker(); p.preferredDatePickerStyle = .compact; p.datePickerMode = .date; p.accessibilityIdentifier = "date"; return p
                    }, modifier: Modifier.size(160, 40))
                    Box(Modifier.height(1200)) {}
                }
            }
            let view = try XCTUnwrap(t.view)
            view.runTestFrame(nanos: 5_000_000_000, sendClock: false, draw: true)
            let date = try XCTUnwrap(container(view, "date")?.subviews.first)
            date.layoutIfNeeded()
            var buttons: [UIView] = []
            func find(_ v: UIView) { if v is UIButton { buttons.append(v) }; v.subviews.forEach(find) }
            find(date)
            XCTAssertFalse(buttons.isEmpty)
            for b in buttons { XCTAssertFalse(view.nativeKeepsDrag(b, horizontal: false, held: 0.05)) }
        }
    }

    /// A native control inside a Popup gets its touches (the popup region otherwise belongs to Compose).
    func testNativeControlInsidePopupReceivesHit() throws {
        try runComposeUiTest(size: CGSize(width: 300, height: 300)) { t in
            try t.setContent {
                Box(Modifier.fillMaxSize()) {
                    Popup(alignment: .topStart, offset: CGPoint(x: 20, y: 20)) {
                        Column(Modifier.size(200, 120).background(Color(0.2, 0.2, 0.2))) {
                            Text("popup")
                            UIKitView(factory: { () -> UISwitch in let s = UISwitch(); s.accessibilityIdentifier = "pswitch"; return s },
                                      modifier: Modifier.size(63, 31))
                        }
                    }
                }
            }
            let view = try XCTUnwrap(t.view)
            view.runTestFrame(nanos: 5_000_000_000, sendClock: false, draw: true)
            let c = try XCTUnwrap(container(view, "pswitch"))
            let sw = try XCTUnwrap(c.subviews.first)
            let center = c.convert(CGPoint(x: c.bounds.midX, y: c.bounds.midY), to: view)
            let hit = view.hitTest(center, with: nil)
            XCTAssertTrue(hit?.isDescendant(of: sw) == true, "switch in popup gets the touch, got \(String(describing: hit))")
            // Elsewhere in the popup: Compose.
            XCTAssertTrue(view.hitTest(CGPoint(x: 190, y: 120), with: nil) === view)
        }
    }

    /// UIKitView without a size wraps the native view (AndroidView measures its View): a UISwitch gets its
    /// intrinsic size, a compact UIDatePicker its pills.
    func testUIKitViewWrapsNativeSize() throws {
        try runComposeUiTest { t in
            try t.setContent {
                Column {
                    UIKitView(factory: { UISwitch() }, modifier: Modifier.testTag("sw"))
                    UIKitView(factory: { () -> UIDatePicker in
                        let p = UIDatePicker(); p.preferredDatePickerStyle = .compact; p.datePickerMode = .date; return p
                    }, modifier: Modifier.testTag("dp"))
                }
            }
            try t.waitForIdle()
            let sw = try t.onNodeWithTag("sw").fetchSemanticsNode().boundsInRoot
            let dp = try t.onNodeWithTag("dp").fetchSemanticsNode().boundsInRoot
            print("WRAP sw \(sw) intrinsic \(UISwitch().intrinsicContentSize) dp \(dp)")
            XCTAssertEqual(sw.width, UISwitch().intrinsicContentSize.width, accuracy: 1)
            #if targetEnvironment(macCatalyst)
            XCTAssertGreaterThan(dp.width, 60)         // the Mac's is a small field
            #else
            XCTAssertGreaterThan(dp.width, 80)
            #endif
            XCTAssertLessThan(dp.width, 200, "the compact picker wraps its pills, not the row")
        }
    }

    /// The comparison screen's structure: a native view in a weighted Box of a Row, in a scrolling Column.
    func testUIKitViewWrapsInsideWeightedRow() throws {
        try runComposeUiTest { t in
            try t.setContent {
                Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState())) {
                    Row(Modifier.fillMaxWidth().padding(12), spacing: 16, verticalAlignment: .center) {
                        Box(Modifier.weight(1), contentAlignment: .centerStart) { Text("compose") }
                        Box(Modifier.weight(1), contentAlignment: .centerStart) {
                            UIKitView(factory: { UISwitch() }, modifier: Modifier.testTag("sw"))
                        }
                    }
                }
            }
            try t.waitForIdle()
            let sw = try t.onNodeWithTag("sw").fetchSemanticsNode().boundsInRoot
            let view = try XCTUnwrap(t.view)
            view.runTestFrame(nanos: 0, sendClock: false, draw: true)
            for c in view.interopContainers { print("WRAP2 container \(c.frame) view \(c.subviews.first?.frame ?? .zero) layout \(c.layoutFrame) vf \(c.viewFrame) hidden \(c.isHidden)") }
            print("WRAP2 sw \(sw)")
            let c = try XCTUnwrap(view.interopContainers.first)
            XCTAssertEqual(c.viewFrame.size.width, sw.width, accuracy: 1, "native view gets the wrapped size")
            XCTAssertEqual(sw.width, UISwitch().intrinsicContentSize.width, accuracy: 1)
        }
    }


    func testUpdateRunsAgainAndReleaseRuns() throws {
        let name = mutableStateOf("a"), show = mutableStateOf(true)
        var released = 0
        try runComposeUiTest(size: CGSize(width: 200, height: 200)) { t in
            try t.setContent {
                if show.value {
                    let n = name.value
                    UIKitView(factory: { UIView() }, modifier: Modifier.size(100, 100), update: { $0.accessibilityIdentifier = n }, onRelease: { _ in released += 1 })
                }
            }
            let view = try XCTUnwrap(t.view)
            XCTAssertNotNil(container(view, "a"))
            name.value = "b"
            try t.waitForIdle()
            XCTAssertNotNil(container(view, "b"), "update runs with the new value")
            show.value = false
            try t.waitForIdle()
            XCTAssertEqual(released, 1)
        }
    }
}
