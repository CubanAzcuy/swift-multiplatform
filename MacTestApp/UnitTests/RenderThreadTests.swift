#if DEBUG && MC_RENDER_THREAD
import XCTest
import UIKit
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

/// The experimental render thread: hand-over order, and what a frame that is late, lost or captured still shows.
@MainActor
final class RenderThreadTests: XCTestCase {
    private let red = mutableStateOf(false)

    func testMailboxHandsOverOneAtATime() {
        let box = FrameMailbox<Int>()
        XCTAssertTrue(box.offer(1))
        XCTAssertFalse(box.offer(2), "the first still waits")
        XCTAssertFalse(box.isFree)
        XCTAssertEqual(box.take(), 1)
        XCTAssertTrue(box.offer(3), "one may wait while another runs")
        let log = Log(), drained = expectation(description: "drained")
        DispatchQueue.global().async { box.drain(); log.add("drained"); drained.fulfill() }
        Thread.sleep(forTimeInterval: 0.05)
        log.add("first done"); box.done()
        XCTAssertEqual(box.take(), 3)
        Thread.sleep(forTimeInterval: 0.05)
        log.add("second done"); box.done()
        wait(for: [drained], timeout: 5)
        XCTAssertEqual(log.all, ["first done", "second done", "drained"])
    }

    func testFramesAreHandedOverAndTheViewStillPauses() throws {
        try page { view in
            let before = view.framesHandedOver      // the first frame, with the view's size, is the main thread's
            self.red.value = true
            self.run(0.3)
            XCTAssertGreaterThan(view.framesHandedOver, before)
            XCTAssertEqual(view.renderInbox.outstanding, 0)
            XCTAssertTrue(view.isIdle)
            XCTAssertEqual(try self.middle(view), [255, 0, 0])
        }
    }

    /// The GPU shows them: one may be encoded and one wait. The main thread shows them: one at a time, as each holds a drawable.
    func testNothingIsBuiltWhileAFrameWaitsForTheThread() throws {
        for (mode, most) in [(ComposeView.RenderThreadMode.main, 1), (.gpu, 2)] {
            ComposeView.renderThreadMode = mode
            defer { ComposeView.renderThreadMode = .main }
            try page { view in
                let gate = DispatchSemaphore(value: 0)
                view.renderer.beforeSend = { _ = gate.wait(timeout: .now() + 2) }
                defer { view.renderer.beforeSend = nil }
                let before = view.framesHandedOver, fence = view.renderer.context.fence
                for i in 0..<8 { self.red.value = i % 2 == 0; self.run(0.03) }
                XCTAssertEqual(view.framesHandedOver - before, most)
                XCTAssertEqual(view.renderInbox.outstanding, most)
                XCTAssertEqual(fence.horizon - fence.submitted, UInt64(most), "releases wait for every commit")
                XCTAssertFalse(view.isIdle)
                gate.signal(); gate.signal(); gate.signal(); gate.signal()
                self.run(0.3)
                XCTAssertEqual(view.renderInbox.outstanding, 0)
                XCTAssertEqual(fence.horizon, fence.submitted)
            }
        }
    }

    /// Two views hand over, and the main thread waits for both: a drawable not yet shown must not keep the thread waiting for one.
    func testWaitingForTwoViewsIsShort() throws {
        try page { a in
            try self.page { b in
                a.renderer.beforeSend = { Thread.sleep(forTimeInterval: 0.03) }
                b.renderer.beforeSend = { Thread.sleep(forTimeInterval: 0.03) }
                for i in 0..<6 {
                    self.red.value = i % 2 == 0
                    self.run(0.02)
                    let start = CACurrentMediaTime()
                    a.trimMemory()
                    XCTAssertLessThan(CACurrentMediaTime() - start, 0.5)
                }
                b.drainRenderThread()
                a.renderer.beforeSend = nil; b.renderer.beforeSend = nil
            }
        }
    }

    func testCaptureWaitsForTheThread() throws {
        try page { view in
            view.renderer.beforeSend = { Thread.sleep(forTimeInterval: 0.2) }
            defer { view.renderer.beforeSend = nil }
            self.red.value = true
            self.run(0.05)
            XCTAssertEqual(view.renderInbox.outstanding, 1)
            XCTAssertEqual(try self.middle(view), [255, 0, 0])
            XCTAssertEqual(view.renderInbox.outstanding, 0)
        }
    }

    /// Refused outright (no frame slot): the main thread records its layers as not drawn.
    func testALostFrameDrawsItsLayersAgain() throws {
        try page { view in
            view.renderer.refuseFrames = 1
            self.red.value = true
            self.run(0.3)
            XCTAssertEqual(view.renderer.refuseFrames, 0)
            XCTAssertEqual(try self.middle(view), [255, 0, 0])
        }
    }

    /// Shown by the main thread: in the order they were built, and none is left behind.
    func testBothWaysOfShowingAFrame() throws {
        for mode in [ComposeView.RenderThreadMode.main, .gpu] {
            ComposeView.renderThreadMode = mode
            defer { ComposeView.renderThreadMode = .main }
            try page { view in
                for i in 0..<20 { self.red.value = i % 2 == 0; self.run(0.017) }
                self.run(0.3)
                XCTAssertEqual(view.metalLayer.presentsWithTransaction, mode == .main)
                XCTAssertGreaterThan(view.framesHandedOver, 5)
                XCTAssertEqual(view.renderInbox.outstanding, 0)
                XCTAssertTrue(view.isIdle)
            }
        }
    }

    /// A new size is drawn by the main thread at once, after what was on its way.
    func testANewSizeWaitsForTheThread() throws {
        try page { view in
            view.renderer.beforeSend = { Thread.sleep(forTimeInterval: 0.1) }
            defer { view.renderer.beforeSend = nil }
            self.red.value = true
            self.run(0.03)
            view.frame.size = CGSize(width: 80, height: 90)
            view.layoutIfNeeded()
            XCTAssertEqual(view.renderInbox.outstanding, 0)
            XCTAssertGreaterThan(view.resizeFramesPresented, 0)
            XCTAssertEqual(try self.middle(view), [255, 0, 0])
        }
    }

    func testAViewCanGoWhileItsFrameIsOnItsWay() throws {
        weak var gone: ComposeView?
        try autoreleasepool {
            try page { view in
                gone = view
                view.renderer.beforeSend = { Thread.sleep(forTimeInterval: 0.1) }
                self.red.value = true
                self.run(0.03)
            }
        }
        let deadline = Date().addingTimeInterval(1.5)
        while gone != nil, Date() < deadline { run(0.05) }
        XCTAssertNil(gone)
    }

    func testScreensWithNativeViewsStayOnTheMainThread() throws {
        try page(native: true) { view in
            self.red.value = true
            self.run(0.3)
            XCTAssertEqual(view.framesHandedOver, 0)
            XCTAssertGreaterThan(view.renderedFrameCount, 0)
        }
    }

    func testTheSwitchKeepsFramesOnTheMainThread() throws {
        ComposeView.renderThreadMode = .off
        defer { ComposeView.renderThreadMode = .main }
        try page { view in XCTAssertEqual(view.framesHandedOver, 0) }
    }

    private func page(native: Bool = false, _ body: (ComposeView) throws -> Void) throws {
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(x: 0, y: 0, width: 100, height: 100)
        let red = red
        let view = try XCTUnwrap(ComposeView(frame: window.bounds) {
            Box(Modifier.fillMaxSize().graphicsLayer { $0.compositingStrategy = .offscreen }
                .drawBehind { s in s.drawRect(red.value ? Color(1, 0, 0) : Color(0, 0, 1)) }) {
                if native { UIKitView(factory: { UIView() }, modifier: Modifier.size(10)) }
            }
        })
        window.addSubview(view)
        window.isHidden = false
        defer { window.isHidden = true; view.removeFromSuperview() }
        run(0.3)
        try body(view)
    }

    private func run(_ s: TimeInterval) { RunLoop.main.run(until: Date().addingTimeInterval(s)) }

    private func middle(_ view: ComposeView) throws -> [Int] {
        let img = try XCTUnwrap(view.captureImage(redrawAll: false))
        let data = try XCTUnwrap(img.dataProvider?.data) as Data      // BGRA
        let o = img.height / 2 * img.bytesPerRow + img.width / 2 * 4
        return [Int(data[o + 2]), Int(data[o + 1]), Int(data[o])]
    }

    private final class Log: @unchecked Sendable {
        private let lock = NSLock()
        private(set) var all: [String] = []
        func add(_ s: String) { lock.lock(); all.append(s); lock.unlock() }
    }
}
#endif
