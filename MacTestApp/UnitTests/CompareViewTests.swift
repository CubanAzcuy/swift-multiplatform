import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
import SwiftMultiplatformRuntime

private let staticLocal = staticCompositionLocalOf { "none" }
private let dynamicLocal = compositionLocalOf { "none" }

/// ComposeView and WindowRecomposer of Compose 1.13.1: parent contexts, and views that share a recomposer.
@MainActor final class CompareViewTests: XCTestCase {
    private var frame: Int64 = 0
    private func step(_ views: ComposeView...) {
        for v in views { frame += 16_000_000; v.runTestFrame(nanos: frame) }
    }
#if canImport(UIKit)
    private func view(_ content: @escaping () -> Void) throws -> ComposeView {
        try XCTUnwrap(ComposeView(frame: CGRect(x: 0, y: 0, width: 100, height: 100), content: content))
    }

    func testParentContextFollowsLaterChanges() throws {
        let fixed = mutableStateOf("a"), changing = mutableStateOf("x"), tick = mutableStateOf(0)
        var context: CompositionContext?
        let parent = try view {
            CompositionLocalProvider(staticLocal.provides(fixed.value), dynamicLocal.provides(changing.value)) {
                _ = tick.value
                context = rememberCompositionContext()
            }
        }
        var seen: [String] = [], made = 0
        let child = try view {}
        child.setParentCompositionContext(try XCTUnwrap(context))
        child.setContent {
            _ = remember { () -> Int in made += 1; return made }
            seen.append("\(staticLocal.current) \(dynamicLocal.current)")
        }
        step(parent, child)
        XCTAssertEqual(seen.last, "a x")
        fixed.value = "b"; step(parent, child, child)
        XCTAssertEqual(seen.last, "b x", "a static local's change reaches the child")
        changing.value = "y"; step(parent, child, child)
        XCTAssertEqual(seen.last, "b y")
        // The same place's context again: nothing is composed anew.
        tick.value = 1; step(parent)
        child.setParentCompositionContext(context)
        step(child)
        XCTAssertEqual(made, 1, "the child kept what it remembered")
        child.setParentCompositionContext(nil)
        step(child)
        XCTAssertEqual(seen.last, "none none")
    }
#endif

    private final class Host: RecomposerHost {
        var frames = 0
        func frameWanted() { frames += 1 }
        func compose(_ body: () -> Void) { body() }
    }

    func testOneViewDrivesItsRecomposerAsBefore() {
        let recomposer = Recomposer(), views = RecomposerViews.of(recomposer), one = Host()
        var ticks = 0
        views.clock = { ticks += 1 }
        views.join(one)
        XCTAssertFalse(views.usesClock)
        views.request()
        XCTAssertEqual(one.frames, 1); XCTAssertEqual(ticks, 0)
        var at: Int64 = 0
        recomposer.frameClock.withFrameNanos { at = $0 }
        views.viewFrame(5)
        XCTAssertEqual(at, 5)
        XCTAssertTrue(RecomposerViews.of(recomposer) === views)
    }

    func testSharedRecomposerTicksOncePerFrame() {
        let recomposer = Recomposer(), views = RecomposerViews.of(recomposer), one = Host(), two = Host()
        var ticks = 0
        views.clock = { ticks += 1 }
        views.join(one); views.join(two)
        XCTAssertTrue(views.usesClock)
        var frames: [Int64] = []
        func wait() { recomposer.frameClock.withFrameNanos { frames.append($0); if frames.count < 3 { wait() } } }
        wait()
        XCTAssertGreaterThan(ticks, 0)
        XCTAssertEqual(one.frames + two.frames, 0, "no view is drawn for an animation that changes nothing")
        views.viewFrame(10)
        XCTAssertEqual(frames, [], "a view's own frame leaves the clock to the window")
        views.tick(10); views.tick(10)
        XCTAssertEqual(frames, [10])
        // Stopped: nothing runs until it starts again.
        views.isPaused = true
        views.tick(20)
        XCTAssertEqual(frames, [10])
        let asked = ticks
        views.isPaused = false
        XCTAssertGreaterThan(ticks, asked)
        views.tick(30)
        XCTAssertEqual(frames, [10, 30])
        // One view left: it takes the frames over.
        views.leave(two)
        XCTAssertFalse(views.usesClock)
        XCTAssertGreaterThan(one.frames, 0)
        views.viewFrame(40)
        XCTAssertEqual(frames, [10, 30, 40])
        withExtendedLifetime(recomposer) {}
    }

    func testDetachedViewUsesTheWindowsClockAndViewsWithoutOneShareFrames() {
        let recomposer = Recomposer(), views = RecomposerViews.of(recomposer), one = Host()
        views.clock = {}
        views.join(one)
        views.setDetached(one, true)
        XCTAssertTrue(views.usesClock)
        views.setDetached(one, false)
        XCTAssertFalse(views.usesClock)

        // No window clock (an app's recomposer): every view is asked, and the clock moves once for each vsync.
        let own = Recomposer(), other = RecomposerViews.of(own), a = Host(), b = Host()
        other.join(a); other.join(b)
        other.request()
        XCTAssertEqual([a.frames, b.frames], [1, 1])
        withExtendedLifetime((recomposer, own)) {}
    }
}
