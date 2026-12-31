import UIKit
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformMaterial3

/// Cupertino components: behaviour (bindings, gestures, presentation) and motion against native UIKit
/// samples recorded on iOS 26.5 (NativeMotionSampleTests: presentation-layer positions, normalized 0→1).
@MainActor
final class CupertinoTests: XCTestCase {

    // MARK: Motion vs native samples

    /// (t seconds, normalized progress) recorded from UIKit.
    static let nativeSegmented: [(Double, Double)] = [(0.028, 0.102), (0.055, 0.303), (0.082, 0.409), (0.110, 0.601), (0.139, 0.750),
        (0.167, 0.808), (0.194, 0.895), (0.221, 0.949), (0.249, 0.967), (0.277, 0.990), (0.305, 1.001), (0.333, 1.004), (0.360, 1.006)]
    static let nativeSwitch: [(Double, Double)] = [(0.028, 0.142), (0.055, 0.393), (0.083, 0.509), (0.111, 0.693), (0.138, 0.816),
        (0.166, 0.859), (0.194, 0.919), (0.222, 0.954), (0.250, 0.966), (0.278, 0.981), (0.306, 0.990), (0.334, 0.992), (0.360, 1.000)]
    static let nativeSheet: [(Double, Double)] = [(0.028, 0.069), (0.055, 0.175), (0.082, 0.386), (0.109, 0.594), (0.136, 0.655),
        (0.164, 0.788), (0.192, 0.864), (0.219, 0.889), (0.247, 0.935), (0.274, 0.960), (0.302, 0.969), (0.330, 0.982), (0.357, 0.989)]
    static let nativePush: [(Double, Double)] = [(0.028, 0.441), (0.054, 0.556), (0.081, 0.652), (0.108, 0.792), (0.136, 0.841),
        (0.163, 0.909), (0.191, 0.949), (0.218, 0.962), (0.246, 0.979), (0.274, 0.988), (0.300, 0.991), (0.327, 0.995), (0.354, 0.998)]

    /// Runs `spec` 0 → 1 through the framework's animation engine on virtual time (4 ms frames) and returns
    /// the trajectory.
    private func trajectory(_ spec: AnimationSpec, seconds: Double = 0.4, scale: Float = 1) throws -> [(Double, Double)] {
        var out: [(Double, Double)] = []
        try runComposeUiTest(size: CGSize(width: 100, height: 100)) { t in
            let target = mutableStateOf(Float(0))
            var latest: MutableState<Float>?
            try t.setContent {
                let s = animateValueAsState(target.value, converter: .float, animationSpec: spec)
                latest = s
                Box(Modifier.size(10).drawBehind { _ in _ = s.value }) {}
            }
            t.mainClock.autoAdvance = false
            target.value = scale
            t.mainClock.advanceTimeBy(4)    // frame that starts the animation
            let start = t.mainClock.nanos
            for _ in 0..<Int(seconds / 0.004) {
                t.mainClock.advanceTimeBy(4, ignoreFrameDuration: true)
                out.append((Double(t.mainClock.nanos - start) / 1e9, Double((latest?.value ?? 0) / scale)))
            }
        }
        return out
    }

    /// RMS between ours and native, allowing a small start offset (UIKit's commit latency, ≤ 20 ms).
    private func rms(_ ours: [(Double, Double)], _ native: [(Double, Double)]) -> Double {
        func at(_ t: Double) -> Double {
            guard t > 0 else { return 0 }
            guard let i = ours.firstIndex(where: { $0.0 >= t }) else { return ours.last?.1 ?? 1 }
            if i == 0 { return ours[0].1 * t / max(ours[0].0, 1e-9) }
            let (t0, v0) = ours[i - 1], (t1, v1) = ours[i]
            return v0 + (v1 - v0) * (t - t0) / (t1 - t0)
        }
        var best = Double.infinity
        for shift in stride(from: -0.02, through: 0.02, by: 0.002) {
            let e = native.reduce(0) { $0 + pow(at($1.0 + shift) - $1.1, 2) } / Double(native.count)
            best = min(best, sqrt(e))
        }
        return best
    }

    func testSegmentedSpringMatchesNative() throws {
        let tr = try trajectory(CupertinoMotion.segmented)
        let e = rms(tr, Self.nativeSegmented)
        // No visible snap at the end: still short of 1 at 250 ms like UIKit (≈0.97), not clamped early.
        XCTAssertLessThan(tr.first(where: { $0.0 >= 0.25 })!.1, 0.995, "segmented lens must not snap to its target early")
        XCTAssertLessThan(e, 0.035, "segmented lens vs UISegmentedControl: rms \(e)")
    }
    func testToggleSpringMatchesNative() throws {
        let e = rms(try trajectory(CupertinoMotion.toggle), Self.nativeSwitch)
        XCTAssertLessThan(e, 0.035, "switch thumb vs UISwitch: rms \(e)")
    }
    func testSheetSpringMatchesNative() throws {
        let e = rms(try trajectory(CupertinoMotion.sheetPresent, scale: 459), Self.nativeSheet)   // points (459 pt medium sheet)
        XCTAssertLessThan(e, 0.035, "sheet vs UISheetPresentationController: rms \(e)")
    }
    func testNavigationSpringMatchesNative() throws {
        let e = rms(try trajectory(CupertinoMotion.navigation), Self.nativePush)
        XCTAssertLessThan(e, 0.05, "push vs UINavigationController: rms \(e)")
    }
    /// Negative control: a generic spring (Compose's default) is visibly off the native curve.
    func testDefaultSpringDoesNotMatchNative() throws {
        let e = rms(try trajectory(.spring(dampingRatio: 1, stiffness: 1500)), Self.nativeSegmented)
        XCTAssertGreaterThan(e, 0.08, "the comparison must be able to tell springs apart: rms \(e)")
    }

    // MARK: Controls

    func testToggleTapAndSemantics() throws {
        let on = mutableStateOf(false)
        try runComposeUiTest { t in
            try t.setContent { Toggle("Wi-Fi", isOn: on) }
            try t.onNodeWithContentDescription("Wi-Fi").assertIsOff()
            // Tap the switch at the trailing end of the row.
            try t.onNodeWithContentDescription("Wi-Fi").performTouchInput { s in s.click(CGPoint(x: s.width - 20, y: s.centerY)) }
            try t.waitForIdle()
            XCTAssertTrue(on.value)
            try t.onNodeWithContentDescription("Wi-Fi").assertIsOn()
        }
    }

    // MARK: Interactive pop (iOS 26: from anywhere on the page)

    private func pushedPage(_ nav: NavigationController, _ t: ComposeUiTest, _ page: @escaping () -> Void) throws {
        try t.setContent { NavigationStack(controller: nav) { NavigationTitle("Root"); Text("root page") } }
        nav.push { NavigationTitle("Detail"); page() }
        t.mainClock.advanceTimeBy(1500)
        try t.waitForIdle()
        XCTAssertEqual(nav.pages.value.count, 1)
    }

    func testBackSwipeFromMidPagePops() throws {
        let nav = NavigationController()
        try runComposeUiTest(size: CGSize(width: 400, height: 700)) { t in
            try pushedPage(nav, t) { Text("detail body", modifier: Modifier.testTag("body")) }
            try t.onRoot().performTouchInput { s in
                s.swipe(start: CGPoint(x: 150, y: 400), end: CGPoint(x: 390, y: 400), durationMillis: 150)
            }
            t.mainClock.advanceTimeBy(1500)
            try t.waitForIdle()
            XCTAssertEqual(nav.pages.value.count, 0, "a fast swipe right from mid-page pops")
        }
    }

    func testShortSlowBackSwipeCancels() throws {
        let nav = NavigationController()
        try runComposeUiTest(size: CGSize(width: 400, height: 700)) { t in
            try pushedPage(nav, t) { Text("detail body") }
            try t.onRoot().performTouchInput { s in
                s.swipe(start: CGPoint(x: 100, y: 400), end: CGPoint(x: 160, y: 400), durationMillis: 1200)
            }
            t.mainClock.advanceTimeBy(1500)
            try t.waitForIdle()
            XCTAssertEqual(nav.pages.value.count, 1, "released before half way, slowly: the page settles back")
            XCTAssertEqual(nav.progress.value, 1, accuracy: 0.001)
        }
    }

    func testLeftwardSwipeDoesNotPop() throws {
        let nav = NavigationController()
        try runComposeUiTest(size: CGSize(width: 400, height: 700)) { t in
            try pushedPage(nav, t) { Text("detail body") }
            try t.onRoot().performTouchInput { s in
                s.swipe(start: CGPoint(x: 350, y: 400), end: CGPoint(x: 50, y: 400), durationMillis: 150)
            }
            t.mainClock.advanceTimeBy(1500)
            try t.waitForIdle()
            XCTAssertEqual(nav.pages.value.count, 1)
            XCTAssertEqual(nav.progress.value, 1, accuracy: 0.001)
        }
    }

    func testSliderOnPushedPageSlidesInsteadOfPopping() throws {
        let nav = NavigationController()
        let v = mutableStateOf(0.0)
        try runComposeUiTest(size: CGSize(width: 400, height: 700)) { t in
            try pushedPage(nav, t) { Slider(value: v, in: 0...10, modifier: Modifier.testTag("slider")) }
            try t.onNodeWithTag("slider").performTouchInput { s in
                s.swipe(start: CGPoint(x: 20, y: s.centerY), end: CGPoint(x: s.width - 20, y: s.centerY), durationMillis: 200)
            }
            t.mainClock.advanceTimeBy(1500)
            try t.waitForIdle()
            XCTAssertGreaterThan(v.value, 5)
            XCTAssertEqual(nav.pages.value.count, 1, "the slider's drag doesn't pop the page")
        }
    }

    func testHorizontalScrollerScrollsBackBeforePopping() throws {
        let nav = NavigationController()
        let scroll = ScrollState(initial: 300)
        try runComposeUiTest(size: CGSize(width: 400, height: 700)) { t in
            try pushedPage(nav, t) {
                Row(Modifier.fillMaxWidth().height(100).testTag("carousel").horizontalScroll(scroll)) {
                    for i in 0..<20 { Box(Modifier.size(120, 100)) { Text("Card \(i)") } }
                }
            }
            try t.onNodeWithTag("carousel").performTouchInput { s in
                s.swipe(start: CGPoint(x: 100, y: s.centerY), end: CGPoint(x: 250, y: s.centerY), durationMillis: 300)
            }
            t.mainClock.advanceTimeBy(3000)
            try t.waitForIdle()
            XCTAssertLessThan(scroll.value, 300, "the carousel scrolled back")
            XCTAssertEqual(nav.pages.value.count, 1, "and the page stayed")
            scroll.scrollTo(0)
            try t.waitForIdle()
            try t.onNodeWithTag("carousel").performTouchInput { s in
                s.swipe(start: CGPoint(x: 100, y: s.centerY), end: CGPoint(x: 390, y: s.centerY), durationMillis: 150)
            }
            t.mainClock.advanceTimeBy(1500)
            try t.waitForIdle()
            XCTAssertEqual(nav.pages.value.count, 0, "at its start, the swipe pops the page")
        }
    }

    func testSwitchDragTurnsOn() throws {
        let on = mutableStateOf(false)
        try runComposeUiTest { t in
            try t.setContent { Switch(checked: on.value, onCheckedChange: { on.value = $0 }) }
            try t.onNode(.isToggleable(), useUnmergedTree: true).performTouchInput { s in
                s.swipe(start: CGPoint(x: 10, y: s.centerY), end: CGPoint(x: s.width + 20, y: s.centerY), durationMillis: 150)
            }
            try t.waitForIdle()
            XCTAssertTrue(on.value, "dragging the thumb across turns the switch on")
        }
    }

    /// UISwitch: the drag commits only when the finger lifts — held at the far end it is still off, and
    /// dragging back before letting go leaves it off.
    func testSwitchCommitsOnlyOnRelease() throws {
        let on = mutableStateOf(false)
        try runComposeUiTest { t in
            try t.setContent { Switch(checked: on.value, onCheckedChange: { on.value = $0 }) }
            let node = t.onNode(.isToggleable(), useUnmergedTree: true)
            var heldValue: Bool?
            try node.performTouchInput { s in
                s.down(CGPoint(x: 16, y: s.centerY))
                for i in 1...10 { s.moveTo(CGPoint(x: 16 + CGFloat(i) * 5, y: s.centerY)) }
                heldValue = on.value
                s.up()
            }
            XCTAssertEqual(heldValue, false, "held at the end: not committed yet")
            try t.waitForIdle()
            XCTAssertTrue(on.value, "released at the end: on")

            try node.performTouchInput { s in
                s.down(CGPoint(x: s.right - 16, y: s.centerY))
                for i in 1...10 { s.moveTo(CGPoint(x: s.right - 16 - CGFloat(i) * 5, y: s.centerY)) }
                for i in 1...10 { s.moveTo(CGPoint(x: s.right - 66 + CGFloat(i) * 5, y: s.centerY)) }
                s.up()
            }
            try t.waitForIdle()
            XCTAssertTrue(on.value, "dragged back before release: unchanged")
        }
    }

    /// Crossing the middle mid-drag flips the track color (the semantics still say off: nothing committed).
    func testSwitchTrackFollowsSideDuringDrag() throws {
        let on = mutableStateOf(false)
        try runComposeUiTest { t in
            try t.setContent { Switch(checked: on.value, onCheckedChange: { on.value = $0 }) }
            var held: Bool?
            try t.onNode(.isToggleable(), useUnmergedTree: true).performTouchInput { s in
                s.down(CGPoint(x: 16, y: s.centerY))
                for i in 1...8 { s.moveTo(CGPoint(x: 16 + CGFloat(i) * 5, y: s.centerY)) }
                held = on.value
                s.up()
            }
            XCTAssertEqual(held, false, "past the middle while held: not committed")
            try t.waitForIdle()
            XCTAssertTrue(on.value)
        }
    }

    /// The thumb follows the finger 1:1 from the touch point (touch slop included): released just past the
    /// middle it turns on.
    func testSwitchThumbFollowsFinger() throws {
        let on = mutableStateOf(false)
        try runComposeUiTest { t in
            try t.setContent { Switch(checked: on.value, onCheckedChange: { on.value = $0 }) }
            let travel = CupertinoMetrics.switchSize.width - CupertinoMetrics.switchThumb.width - 4
            try t.onNode(.isToggleable(), useUnmergedTree: true).performTouchInput { s in
                s.down(CGPoint(x: 16, y: s.centerY))
                s.moveTo(CGPoint(x: 16 + travel * 0.3, y: s.centerY))
                s.moveTo(CGPoint(x: 16 + travel * 0.6, y: s.centerY))
                s.up()
            }
            try t.waitForIdle()
            XCTAssertTrue(on.value, "60% of the travel: on")
        }
    }

    func testSwitchUsesTheNewestCallback() throws {
        let second = mutableStateOf(false)
        var a = 0, b = 0
        try runComposeUiTest { t in
            try t.setContent {
                let change: (Bool) -> Void = second.value ? { _ in b += 1 } : { _ in a += 1 }
                Switch(checked: false, onCheckedChange: change)
            }
            second.value = true
            try t.waitForIdle()
            try t.onNode(.isToggleable(), useUnmergedTree: true).performClick()
            try t.waitForIdle()
            XCTAssertEqual([a, b], [0, 1])
        }
    }

    /// Off is at the right: dragged towards the left it turns on.
    func testSwitchDragRightToLeft() throws {
        let on = mutableStateOf(false)
        try runComposeUiTest { t in
            try t.setContent { CompositionLocalProvider(LocalLayoutDirection.provides(.rtl)) { Switch(checked: on.value, onCheckedChange: { on.value = $0 }) } }
            try t.onNode(.isToggleable(), useUnmergedTree: true).performTouchInput { s in
                s.swipe(start: CGPoint(x: s.width - 10, y: s.centerY), end: CGPoint(x: -20, y: s.centerY), durationMillis: 150)
            }
            try t.waitForIdle()
            XCTAssertTrue(on.value)
        }
    }

    func testSliderAndSegmentsRightToLeft() throws {
        let v = mutableStateOf(0.5), segment = mutableStateOf(0)
        try runComposeUiTest(size: CGSize(width: 300, height: 200)) { t in
            try t.setContent {
                CompositionLocalProvider(LocalLayoutDirection.provides(.rtl)) {
                    Column {
                        Slider(value: v, modifier: Modifier.width(300).testTag("slider"))
                        Box(Modifier.width(300).testTag("seg")) { SegmentedControl(selection: segment, segments: ["A", "B", "C"]) }
                    }
                }
            }
            try t.onNodeWithTag("slider").performTouchInput { s in
                s.swipe(start: CGPoint(x: s.centerX, y: s.centerY), end: CGPoint(x: s.centerX - 60, y: s.centerY), durationMillis: 400)
            }
            try t.waitForIdle()
            XCTAssertGreaterThan(v.value, 0.55, "towards the left is more")
            try t.onNodeWithTag("seg").performTouchInput { s in s.click(CGPoint(x: 20, y: s.centerY)) }
            try t.waitForIdle()
            XCTAssertEqual(segment.value, 2, "the last one is at the left")
        }
    }

    func testSliderDragAndStep() throws {
        let v = mutableStateOf(0.0)
        try runComposeUiTest { t in
            try t.setContent { Slider(value: v, in: 0...10, step: 1, modifier: Modifier.testTag("slider")) }
            try t.onNodeWithTag("slider").performTouchInput { s in
                s.swipe(start: CGPoint(x: 20, y: s.centerY), end: CGPoint(x: s.width / 2, y: s.centerY), durationMillis: 200)
            }
            try t.waitForIdle()
            XCTAssertGreaterThan(v.value, 2)
            XCTAssertEqual(v.value, v.value.rounded(), "stepped slider snaps to whole steps")
        }
    }

    /// UISlider's rule: 9.5 pt don't count, then the finger's distance over the whole track; a flick carries on.
    func testSliderTravelMatchesUISlider() throws {
        for (distance, slow, expected) in [(50.0, true, 0.27), (-30, true, -0.137), (8, true, 0), (50, false, 0.4)] as [(Double, Bool, Double)] {
            let v = mutableStateOf(0.5)
            try runComposeUiTest { t in
                try t.setContent { Slider(value: v, modifier: Modifier.width(150).testTag("slider")) }
                try t.onNodeWithTag("slider").performTouchInput { s in
                    s.down(CGPoint(x: 75, y: s.centerY))
                    for i in 1...10 { s.moveTo(CGPoint(x: 75 + distance * Double(i) / 10, y: s.centerY), delayMillis: slow ? 40 : 5) }
                    if slow { s.advanceEventTime(200) }
                    s.up()
                }
                try t.waitForIdle()
            }
            XCTAssertEqual(v.value - 0.5, expected, accuracy: slow ? 0.01 : 0.03, "\(distance) pt")
        }
    }

    /// Compose's AndroidView: `update` runs again when state only it reads changes.
    func testUIKitViewUpdateFollowsStateItReads() throws {
        let v = mutableStateOf(0.2)
        var slider: UISlider?
        try runComposeUiTest { t in
            try t.setContent {
                UIKitView(factory: { () -> UISlider in let s = UISlider(); slider = s; return s }, update: { $0.value = Float(v.value) })
            }
            XCTAssertEqual(slider?.value ?? 0, 0.2, accuracy: 0.001)
            for x in [0.7, 0.3] {
                v.value = x
                try t.waitForIdle()
                XCTAssertEqual(slider?.value ?? 0, Float(x), accuracy: 0.001)
            }
        }
    }

    func testStepperIncrementsAndClamps() throws {
        let n = mutableStateOf(9)
        try runComposeUiTest { t in
            try t.setContent { Stepper("Count", value: n, in: 0...10) }
            try t.onNodeWithContentDescription("Increment", useUnmergedTree: true).performClick()
            try t.waitForIdle()
            XCTAssertEqual(n.value, 10)
            try t.onNodeWithContentDescription("Increment", useUnmergedTree: true).performClick()
            try t.waitForIdle()
            XCTAssertEqual(n.value, 10, "clamped to the range")
            try t.onNodeWithContentDescription("Decrement", useUnmergedTree: true).performClick()
            try t.waitForIdle()
            XCTAssertEqual(n.value, 9)
        }
    }

    func testSegmentedSelects() throws {
        let sel = mutableStateOf(0)
        try runComposeUiTest { t in
            try t.setContent { SegmentedControl(selection: sel, segments: ["A", "B", "C"]) }
            try t.onNodeWithContentDescription("C", useUnmergedTree: true).performClick()
            try t.waitForIdle()
            XCTAssertEqual(sel.value, 2)
            try t.onNodeWithContentDescription("C", useUnmergedTree: true).assertIsSelected()
        }
    }

    func testMenuPickerSelects() throws {
        let flavor = mutableStateOf("Vanilla")
        try runComposeUiTest { t in
            try t.setContent { Picker("Flavor", selection: flavor, options: ["Vanilla", "Chocolate"]) { $0 } }
            try t.onNodeWithContentDescription("Flavor").performClick()
            try t.waitForIdle()
            try t.onNodeWithText("Chocolate").performClick()
            try t.waitForIdle()
            XCTAssertEqual(flavor.value, "Chocolate")
            try t.onNodeWithText("Chocolate").assertExists()   // the picker label now shows it
        }
    }

    // MARK: Containers

    func testNavigationPushAndBack() throws {
        try runComposeUiTest { t in
            try t.setContent {
                NavigationStack {
                    NavigationTitle("Root")
                    List { Section { NavigationLink("Details") { NavigationTitle("Detail page"); Text("detail body") } } }
                }
            }
            try t.onNodeWithText("Details").performClick()
            try t.waitForIdle()
            try t.onNodeWithText("detail body").assertExists()
            try t.onNodeWithContentDescription("Root").performClick()   // back button is labelled with the previous title
            try t.waitForIdle()
            try t.onNodeWithText("detail body").assertDoesNotExist()
            try t.onNodeWithText("Details").assertExists()
        }
    }

    func testAlertActionDismisses() throws {
        let shown = mutableStateOf(true)
        var deleted = false
        try runComposeUiTest { t in
            try t.setContent {
                Alert("Delete?", isPresented: shown, message: "Gone forever", actions: [.cancel(), .destructive("Delete") { deleted = true }])
            }
            try t.waitForIdle()
            try t.onNodeWithText("Gone forever").assertExists()
            try t.onNodeWithText("Delete").performClick()
            try t.waitForIdle()
            XCTAssertTrue(deleted)
            XCTAssertFalse(shown.value)
            try t.onNodeWithText("Gone forever").assertDoesNotExist()
        }
    }

    /// Pulled past its top a sheet follows the finger, and is where the whole pull puts it however many steps that took.
    func testAPullPastTheTopOfASheetIsBandedOnce() {
        let steps = SheetState(), once = SheetState()
        for s in [steps, once] { s.visibleHeight.snapTo(Float(s.maxHeight)) }
        var last = CGFloat(steps.visibleHeight.value)
        for _ in 0..<100 {
            steps.drag(by: -1)
            XCTAssertGreaterThan(CGFloat(steps.visibleHeight.value), last)
            last = CGFloat(steps.visibleHeight.value)
        }
        once.drag(by: -100)
        XCTAssertEqual(steps.visibleHeight.value, once.visibleHeight.value, accuracy: 0.1)
        for _ in 0..<100 { steps.drag(by: 1) }
        XCTAssertEqual(CGFloat(steps.visibleHeight.value), steps.maxHeight, accuracy: 0.1, "back where it began")
    }

    func testSheetSwipeDownDismisses() throws {
        let shown = mutableStateOf(true)
        try runComposeUiTest { t in
            try t.setContent {
                Sheet(isPresented: shown, detents: [.medium, .large]) { Text("sheet body", modifier: Modifier.testTag("body")) }
            }
            try t.waitForIdle()
            let body = try t.onNodeWithTag("body").getBoundsInRoot()
            XCTAssertGreaterThan(body.minY, 844 * 0.4, "starts at the medium detent")
            try t.onNodeWithTag("body").performTouchInput { s in
                s.swipe(start: CGPoint(x: 60, y: 10), end: CGPoint(x: 60, y: 700), durationMillis: 150)
            }
            try t.waitForIdle()
            XCTAssertFalse(shown.value, "dragging below the smallest detent dismisses")
            try t.onNodeWithText("sheet body").assertDoesNotExist()
        }
    }

    func testTabViewSwitchesAndKeepsState() throws {
        try runComposeUiTest { t in
            try t.setContent {
                TabView {
                    Tab("One", systemImage: "1.circle") {
                        let count = remember { mutableStateOf(0) }
                        Button("count \(count.value)") { count.value += 1 }
                    }
                    Tab("Two", systemImage: "2.circle") { Text("second tab") }
                }
            }
            try t.onNodeWithText("count 0").performClick()
            try t.waitForIdle()
            try t.onNodeWithContentDescription("Two").performClick()
            try t.waitForIdle()
            try t.onNodeWithText("second tab").assertExists()
            try t.onNodeWithContentDescription("One").performClick()
            try t.waitForIdle()
            try t.onNodeWithText("count 1").assertExists()   // the tab kept its state
        }
    }

    func testInsetGroupedRowMetrics() throws {
        // Depends on the window, so it is read while composing.
        var margin: CGFloat = 0
        try runComposeUiTest(size: CGSize(width: 402, height: 874)) { t in
            try t.setContent {
                margin = CupertinoMetrics.isGlass && !Pad.isRoomy ? 16 : 20
                List { Section("Header") {
                    ListRow(title: "Row", modifier: Modifier.testTag("row"), onClick: {})
                } }
            }
            let r = try t.onNodeWithTag("row").getBoundsInRoot()
            XCTAssertEqual(r.height, CupertinoMetrics.isGlass ? 52 : 44, accuracy: 0.5, "SwiftUI's inset grouped row height")
            XCTAssertEqual(r.minX, margin, accuracy: 0.5, "section margin")
            XCTAssertEqual(r.width, 402 - 2 * margin, accuracy: 0.5)
        }
    }

    // MARK: Extras

    func testSwipeActionsRevealAndRun() throws {
        var archived = 0, deleted = 0
        try runComposeUiTest { t in
            try t.setContent {
                List { Section {
                    SwipeActionsRow(trailing: [SwipeAction("Delete", role: .destructive) { deleted += 1 },
                                               SwipeAction("Archive") { archived += 1 }], allowsFullSwipe: false,
                                    modifier: Modifier.testTag("row")) { ListRow(title: "Mail") }
                } }
            }
            // A short swipe left past half the action width keeps the actions open.
            try t.onNodeWithTag("row").performTouchInput { s in
                s.swipe(start: CGPoint(x: s.width - 20, y: s.centerY), end: CGPoint(x: s.width - 160, y: s.centerY), durationMillis: 200)
            }
            try t.waitForIdle()
            try t.onNodeWithContentDescription("Archive", useUnmergedTree: true).assertIsDisplayed().performClick()
            try t.waitForIdle()
            XCTAssertEqual(archived, 1)
            XCTAssertEqual(deleted, 0)
        }
    }

    func testFullSwipeRunsFirstAction() throws {
        var deleted = 0
        try runComposeUiTest { t in
            try t.setContent {
                List { Section {
                    SwipeActionsRow(trailing: [SwipeAction("Delete", role: .destructive) { deleted += 1 }],
                                    modifier: Modifier.testTag("row")) { ListRow(title: "Mail") }
                } }
            }
            try t.onNodeWithTag("row").performTouchInput { s in
                s.swipe(start: CGPoint(x: s.width - 10, y: s.centerY), end: CGPoint(x: 5, y: s.centerY), durationMillis: 200)
            }
            try t.waitForIdle()
            XCTAssertEqual(deleted, 1, "swiping past 60 % runs the first trailing action")
        }
    }

    func testFullScreenCoverPresentsAndDismisses() throws {
        let shown = mutableStateOf(false)
        try runComposeUiTest { t in
            try t.setContent {
                Text("under")
                FullScreenCover(isPresented: shown) {
                    let dismiss = LocalDismiss.current
                    Button("Close cover") { dismiss() }
                }
            }
            try t.onNodeWithText("Close cover").assertDoesNotExist()
            shown.value = true
            try t.waitForIdle()
            try t.onNodeWithText("Close cover").assertIsDisplayed().performClick()
            try t.waitForIdle()
            XCTAssertFalse(shown.value)
            try t.onNodeWithText("Close cover").assertDoesNotExist()
        }
    }

    func testGaugeReportsProgress() throws {
        try runComposeUiTest { t in
            try t.setContent { Gauge(value: 30, in: 0...120, modifier: Modifier.testTag("g")) }
            try t.onNodeWithTag("g").assertRangeInfoEquals(0.25, range: 0...1)
        }
    }

    func testContentUnavailableHasHeading() throws {
        try runComposeUiTest { t in
            try t.setContent { ContentUnavailableView_.search(text: "zebra") }
            try t.onNode(.isHeading()).assertTextContains("zebra", substring: true)
        }
    }

    // MARK: Editing, search, toolbars, restoration

    func testEditModeDeleteRow() throws {
        let items = mutableStateOf(["A", "B", "C"])
        try runComposeUiTest { t in
            try t.setContent {
                CompositionLocalProvider(LocalEditMode.provides(.constant(true))) {
                    List { Section { EditableForEach(items, id: { $0 }) { ListRow(title: $0) } } }
                }
            }
            try t.onAllNodesWithContentDescription("Delete", useUnmergedTree: true).assertCountEquals(3)
            try t.onAllNodesWithContentDescription("Delete", useUnmergedTree: true)[1].performClick()
            try t.waitForIdle()
            try t.onNodeWithContentDescription("Confirm Delete", useUnmergedTree: true).performClick()
            try t.waitForIdle()
            XCTAssertEqual(items.value, ["A", "C"])
        }
    }

    func testEditModeReorderByDrag() throws {
        let items = mutableStateOf(["A", "B", "C", "D"])
        try runComposeUiTest { t in
            try t.setContent {
                CompositionLocalProvider(LocalEditMode.provides(.constant(true))) {
                    List { Section { EditableForEach(items, id: { $0 }, onDelete: false) { ListRow(title: $0) } } }
                }
            }
            let h = try t.onNodeWithText("A").getBoundsInRoot()
            let rowH = try t.onNodeWithText("B").getBoundsInRoot().minY - h.minY
            // Drag A's grip down two rows.
            try t.onAllNodesWithContentDescription("Reorder", useUnmergedTree: true)[0].performTouchInput { s in
                s.swipe(start: s.center, end: CGPoint(x: s.centerX, y: s.centerY + rowH * 2), durationMillis: 300)
            }
            try t.waitForIdle()
            XCTAssertEqual(items.value, ["B", "C", "A", "D"])
        }
    }

    func testEditModeMultiSelect() throws {
        let items = mutableStateOf(["A", "B"])
        let sel = mutableStateOf(Set<String>())
        try runComposeUiTest { t in
            try t.setContent {
                CompositionLocalProvider(LocalEditMode.provides(.constant(true))) {
                    List { Section { EditableForEach(items, id: { $0 }, selection: Binding(sel)) { ListRow(title: $0) } } }
                }
            }
            try t.onAllNodesWithContentDescription("Select", useUnmergedTree: true)[1].performClick()
            try t.waitForIdle()
            XCTAssertEqual(sel.value, ["B"])
        }
    }

    func testSwipeToDeleteOutsideEditMode() throws {
        let items = mutableStateOf(["A", "B"])
        try runComposeUiTest { t in
            try t.setContent { List { Section { EditableForEach(items, id: { $0 }) { ListRow(title: $0, modifier: Modifier.testTag($0)) } } } }
            try t.onNodeWithTag("A").performTouchInput { s in
                s.swipe(start: CGPoint(x: s.width - 10, y: s.centerY), end: CGPoint(x: 5, y: s.centerY), durationMillis: 200)
            }
            try t.waitForIdle()
            XCTAssertEqual(items.value, ["B"])
        }
    }

    func testSearchableAndBottomToolbar() throws {
        let q = mutableStateOf("")
        var composed = false
        try runComposeUiTest { t in
            try t.setContent {
                NavigationStack {
                    NavigationTitle("Mail")
                    Searchable(text: q, prompt: "Search mail")
                    BottomToolbar { ToolbarButton("Compose") { composed = true } }
                    Text("body")
                }
            }
            try t.onNodeWithText("Search mail", substring: true).assertExists()
            try t.onNodeWithContentDescription("Compose").performClick()
            try t.waitForIdle()
            XCTAssertTrue(composed)
            // The search field sits below the large title.
            let titles = try t.onAllNodesWithText("Mail").fetchSemanticsNodes().map(\.boundsInRoot.maxY)
            let field = try t.onNodeWithText("Search mail", substring: true).getBoundsInRoot()
            XCTAssertGreaterThan(field.minY, try XCTUnwrap(titles.max(), "no title") - 1, "search field sits below the large title")
        }
    }

    func testRestoredPathBuildsStackWithoutAnimation() throws {
        let path = mutableStateOf(["one", "two"])
        try runComposeUiTest { t in
            t.mainClock.autoAdvance = false
            try t.setContent {
                NavigationStack(path: path, root: { NavigationTitle("Root"); Text("root body") },
                                destination: { v in NavigationTitle(v); Text("page \(v)") })
            }
            t.mainClock.advanceTimeByFrame()
            t.mainClock.advanceTimeByFrame()
            // Already fully on screen after the first frames: no push animation for a restored stack.
            let b = try t.onNodeWithText("page two").getBoundsInRoot()
            XCTAssertLessThan(b.minX, 40)
        }
    }

    func testButtonVariants() throws {
        var taps = 0
        try runComposeUiTest { t in
            try t.setContent {
                Column {
                    Button("Glass", systemImage: "star", style: .glass) { taps += 1 }
                    Button("Loading", isLoading: true) { taps += 100 }
                    Button(action: { taps += 10 }) { Text("Custom") }
                }
            }
            try t.onNodeWithText("Glass").performClick()
            try t.onNodeWithText("Loading", useUnmergedTree: true).performClick()   // ignored while loading
            try t.onNodeWithText("Custom").performClick()
            try t.waitForIdle()
            XCTAssertEqual(taps, 11)
        }
    }

    // MARK: Liquid Glass lens pixels (T03 slider knob, T07 switch hysteresis)

    private struct PixelError: Error {}
    private struct Bitmap { let data: [UInt8]; let w: Int, h: Int; let scale: CGFloat }

    /// The image's pixels as one RGBA buffer (premultiplied, device pixels).
    private func bitmap(_ img: UIImage) throws -> Bitmap {
        guard let cg = img.cgImage else { throw PixelError() }
        let w = cg.width, h = cg.height
        var data = [UInt8](repeating: 0, count: w * h * 4)
        let ctx = CGContext(data: &data, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                            space: CGColorSpaceCreateDeviceRGB(),
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
        return Bitmap(data: data, w: w, h: h, scale: img.scale)
    }

    private func lum(_ b: Bitmap, _ x: Int, _ y: Int) -> CGFloat {
        let i = (y * b.w + x) * 4
        return (CGFloat(b.data[i]) + CGFloat(b.data[i + 1]) + CGFloat(b.data[i + 2])) / 3 / 255
    }

    /// Luminance at a node-local point.
    private func lum(_ b: Bitmap, node: CGRect, _ p: CGPoint) -> CGFloat {
        lum(b, Int((node.minX + p.x) * b.scale), Int((node.minY + p.y) * b.scale))
    }

    /// Vertical extent (pt) of non-white pixels in a node-local column.
    private func inkHeight(_ img: UIImage, node: CGRect, at x: CGFloat) throws -> CGFloat {
        let b = try bitmap(img)
        let c = Int((node.minX + x) * b.scale)
        var first = -1, last = -1
        for y in Int(node.minY * b.scale)..<Int(node.maxY * b.scale) where lum(b, c, y) < 0.94 {
            if first < 0 { first = y }
            last = y
        }
        guard first >= 0 else { return 0 }
        return CGFloat(last - first + 1) / b.scale
    }

    /// The leftmost/rightmost non-white pixel column (pt from the node's left edge) in a band of node-local
    /// rows, scanning up to `spill` pt past the node's edges (the lens spills past the track).
    private func inkExtent(_ img: UIImage, node: CGRect, band: ClosedRange<CGFloat>, spill: CGFloat = 30) throws
        -> (left: CGFloat, right: CGFloat) {
        let b = try bitmap(img)
        let y0 = Int((node.minY + band.lowerBound) * b.scale), y1 = Int((node.minY + band.upperBound) * b.scale)
        let x0 = max(0, Int((node.minX - spill) * b.scale)), x1 = min(b.w - 1, Int((node.maxX + spill) * b.scale))
        var left = CGFloat.greatestFiniteMagnitude, right = CGFloat(0)
        for y in y0...y1 {
            for x in x0...x1 where lum(b, x, y) < 0.94 {
                let pt = CGFloat(x - Int(node.minX * b.scale)) / b.scale
                left = min(left, pt); right = max(right, pt)
            }
        }
        if left == .greatestFiniteMagnitude { left = 0 }
        return (left, right)
    }

    /// Chromatic (non-gray) pixel count within the node's bounds — the switched-on track colour.
    private func coloredPixels(_ img: UIImage, node: CGRect) throws -> Int {
        let b = try bitmap(img)
        var n = 0
        for y in Int(node.minY * b.scale)..<Int(node.maxY * b.scale) {
            for x in Int(node.minX * b.scale)..<Int(node.maxX * b.scale) {
                let i = (y * b.w + x) * 4
                let r = CGFloat(b.data[i]), g = CGFloat(b.data[i + 1]), bl = CGFloat(b.data[i + 2])
                if max(r, g, bl) - min(r, g, bl) > 30 { n += 1 }
            }
        }
        return n
    }

    /// T03: on touch-down the slider thumb morphs into a Liquid Glass lens and stays glass for the whole
    /// hold; dragging stretches it along the travel axis; release condenses it back to the solid thumb.
    func testSliderGlassLensPersistsWhileHeldAndStretchesOnDrag() throws {
        try XCTSkipUnless(CupertinoMetrics.isGlass, "the Liquid Glass lens is iOS 26 only")
        let v = mutableStateOf(0.0)
        try runComposeUiTest { t in
            try t.setContent { Slider(value: v, in: 0...10, modifier: Modifier.testTag("slider")) }
            let node = t.onNodeWithTag("slider")
            let bounds = try node.getBoundsInRoot()
            let thumbCX = CupertinoMetrics.sliderThumb.width / 2
            let usable = bounds.width - CupertinoMetrics.sliderThumb.width
            let cy = bounds.height / 2
            func shot() throws -> UIImage { try t.onRoot().captureToImage() }

            // At rest: the solid white thumb, and nothing but the 6 pt track right of it.
            let rest = try shot()
            XCTAssertGreaterThan(try lum(bitmap(rest), node: bounds, CGPoint(x: thumbCX - 10, y: cy)), 0.98,
                                 "at rest the thumb is solid white")
            let restInk = try inkHeight(rest, node: bounds, at: thumbCX + 24)

            // Block 1 (finger stays down): the lens lifts and stays glass.
            try node.performTouchInput { s in
                s.down(CGPoint(x: 20, y: s.centerY))
                s.advanceEventTime(150)
            }
            let held = try shot()
            XCTAssertLessThan(try lum(bitmap(held), node: bounds, CGPoint(x: thumbCX - 10, y: cy)), 0.97,
                              "held: the solid thumb condenses into the clear lens (the accent fill shows through)")
            XCTAssertGreaterThan(try inkHeight(held, node: bounds, at: thumbCX + 24), restInk + 12,
                                 "held: the glass lens spills past the rest thumb")

            let band = (cy - 8)...(cy - 5)     // beside the track, inside the lens

            // Block 2 (still down): a fast drag — the lens stretches with the velocity.
            // Without auto-advance: a screenshot would otherwise first let the lens come to rest.
            t.mainClock.autoAdvance = false
            try node.performTouchInput { s in
                for i in 1...10 { s.moveTo(CGPoint(x: 20 + CGFloat(i) * 24, y: s.centerY)) }
            }
            XCTAssertGreaterThan(v.value, 4, "the value follows the finger during the drag")
            let fast = try shot()
            t.mainClock.autoAdvance = true

            // Then let the finger creep in place: the stretch settles back while the lens stays glass.
            try node.performTouchInput { s in
                let x = thumbCX + usable * CGFloat(v.value / 10)
                for i in 0..<4 { s.moveTo(CGPoint(x: x + (i % 2 == 0 ? 1 : -1), y: s.centerY), delayMillis: 30) }
                s.advanceEventTime(3000)                          // the stretch swings like UIKit's before it settles
            }
            let slow = try shot()
            let fastWidth = try inkExtent(fast, node: bounds, band: band)
            let slowWidth = try inkExtent(slow, node: bounds, band: band)
            XCTAssertGreaterThan(fastWidth.right - fastWidth.left, slowWidth.right - slowWidth.left + 3,
                                 "dragging stretches the lens along the travel axis")

            // Block 3: release — the value commits and the lens condenses back to the solid thumb.
            try node.performTouchInput { s in s.up() }
            try t.waitForIdle()
            XCTAssertGreaterThan(v.value, 4, "released: the value committed")
            let settled = try shot()
            let cx = thumbCX + usable * CGFloat(v.value / 10)
            XCTAssertGreaterThan(try lum(bitmap(settled), node: bounds, CGPoint(x: cx - 10, y: cy)), 0.98,
                                 "released: the solid white thumb is back")
            let settledWidth = try inkExtent(settled, node: bounds, band: band)
            XCTAssertGreaterThan(slowWidth.right - slowWidth.left, settledWidth.right - settledWidth.left + 3,
                                 "released: the lens condensed")
        }
    }

    /// T07: the track colour follows the thumb's side with Schmitt-trigger hysteresis (on past 58 % of the
    /// travel from off, off below 42 % from on) — hovering at the middle never rapid-fires it.
    func testSwitchTrackHysteresisAroundMiddle() throws {
        try XCTSkipUnless(CupertinoMetrics.isGlass, "the glass track colour is iOS 26 only")
        let on = mutableStateOf(false)
        try runComposeUiTest { t in
            try t.setContent { Switch(checked: on.value, onCheckedChange: { on.value = $0 }) }
            let node = t.onNode(.isToggleable(), useUnmergedTree: true)
            let bounds = try node.getBoundsInRoot()
            @MainActor func colored() throws -> Int { try self.coloredPixels(try t.onRoot().captureToImage(), node: bounds) }

            try node.performTouchInput { s in
                s.down(CGPoint(x: 16, y: s.centerY))
                s.moveTo(CGPoint(x: 27, y: s.centerY))           // v ≈ 0.50, below the 58 % on-threshold
                for i in 0..<6 { s.moveTo(CGPoint(x: 27 + CGFloat(i % 2), y: s.centerY)) }   // jitter
                s.advanceEventTime(300)
            }
            // The rim splits light into a few hundred coloured pixels; a green track has far more.
            let hovering = try colored()
            XCTAssertLessThan(hovering, 300, "hovering at the middle: the track stays off")
            XCTAssertFalse(on.value, "nothing commits during the drag")

            try node.performTouchInput { s in
                s.moveTo(CGPoint(x: 31, y: s.centerY))           // v ≈ 0.68: past the on-threshold
                s.advanceEventTime(300)
            }
            let flipped = try colored()
            XCTAssertGreaterThan(flipped, hovering * 3, "past 58 % of the travel: the track flips on")

            try node.performTouchInput { s in
                s.moveTo(CGPoint(x: 24, y: s.centerY))           // v ≈ 0.36: below the off-threshold
                s.advanceEventTime(300)
            }
            XCTAssertLessThan(try colored(), flipped / 3, "below 42 %: the track flips back off")

            try node.performTouchInput { s in s.up() }
            try t.waitForIdle()
            XCTAssertFalse(on.value, "released below the middle: stays off")
        }
    }
}
