import XCTest
@testable import SwiftMultiplatform

/// A held button lets go when the pointer leaves it and is pressed again when that comes back, as UIKit's and AppKit's are.
@MainActor
final class PressReentryTests: XCTestCase {
    private func check(_ button: @escaping (MutableInteractionSource, @escaping () -> Void) -> Void, type: PointerType = .mouse) throws {
        #if os(Android) || os(Linux)
        // Clickable.kt, handleNonUpEventIfNeeded: `isOutOfBounds` cancels the input, and nothing brings it back.
        let comesBack = false
        #else
        let comesBack = true
        #endif
        let once = comesBack ? 1 : 0
        let source = MutableInteractionSource()
        var clicks = 0, pressed: MutableState<Bool>?
        try runComposeUiTest(size: CGSize(width: 300, height: 300)) { t in
            try t.setContent {
                let p = source.collectIsPressedAsState()
                let _ = { pressed = p }()
                Box(Modifier.fillMaxSize()) { button(source) { clicks += 1 } }
            }
            let view = try XCTUnwrap(t.view), on = CGPoint(x: 50, y: 20), off = CGPoint(x: 50, y: 200)
            var time: Int64 = 1000
            func send(_ p: CGPoint, _ down: Bool, after: Int64 = 16) throws {
                time += after
                view.pointerDispatcher.process([.init(id: PointerId(value: 7), position: p, pressed: down, pressure: down ? 1 : 0, type: type, altitude: nil, azimuth: nil)],
                                               uptime: time, platform: nil, buttons: PointerButtons(packedValue: down ? 1 : 0))
                try t.waitForIdle()
            }
            try send(on, true); XCTAssertEqual(pressed?.value, true)
            try send(off, true); XCTAssertEqual(pressed?.value, false)
            try send(on, true); XCTAssertEqual(pressed?.value, comesBack, "back on it")
            try send(on, false); XCTAssertEqual(pressed?.value, false)
            XCTAssertEqual(clicks, once)

            try send(on, true, after: 1000); try send(off, true); try send(off, false)
            XCTAssertEqual(clicks, once, "let go beside it")
            XCTAssertEqual(pressed?.value, false)

            try send(off, true, after: 1000); try send(on, true)
            XCTAssertEqual(pressed?.value, false, "the press began elsewhere")
            try send(on, false)
            XCTAssertEqual(clicks, once)
        }
    }

    func testClickable() throws {
        try check { source, click in Box(Modifier.size(100, 40).clickable(interactionSource: source, indication: nil, onClick: click)) }
    }
    func testClickableWithAFinger() throws {
        try check({ source, click in Box(Modifier.size(100, 40).clickable(interactionSource: source, indication: nil, onClick: click)) }, type: .touch)
    }
    func testCombinedClickable() throws {
        try check { source, click in
            Box(Modifier.size(100, 40).combinedClickable(interactionSource: source, indication: nil, onLongClick: { XCTFail("a long press") }, onClick: click))
        }
    }

    /// A held button whose press adds a modifier before it (`shadow(0)` adds none) still clicks, and only once.
    private func checkGrowing(_ handler: @escaping (Modifier, MutableInteractionSource, @escaping () -> Void) -> Modifier) throws {
        let source = MutableInteractionSource()
        var clicks = 0, pressed: MutableState<Bool>?
        try runComposeUiTest(size: CGSize(width: 300, height: 300)) { t in
            try t.setContent {
                let p = source.collectIsPressedAsState()
                let _ = { pressed = p }()
                Box(Modifier.fillMaxSize()) {
                    Box(handler(Modifier.testTag("b").size(100, 40).shadow(p.value ? 6 : 0, clip: false).padding(p.value ? 1 : 0), source) { clicks += 1 })
                }
            }
            for n in 1...2 {
                try t.onNodeWithTag("b").performTouchInput { $0.down(CGPoint(x: 50, y: 20)) }
                try t.waitForIdle()
                XCTAssertEqual(pressed?.value, true)
                try t.onNodeWithTag("b").performTouchInput { $0.advanceEventTime(120); $0.moveBy(CGPoint(x: 1, y: 0)); $0.advanceEventTime(120); $0.up() }
                try t.waitForIdle()
                XCTAssertEqual(pressed?.value, false)
                XCTAssertEqual(clicks, n)
            }
        }
    }
    func testAModifierThatComesWithThePress() throws {
        try checkGrowing { m, source, click in m.clickable(interactionSource: source, indication: nil, onClick: click) }
    }
    func testAModifierThatComesWithThePressOfCombinedClickable() throws {
        try checkGrowing { m, source, click in m.combinedClickable(interactionSource: source, indication: nil, onLongClick: {}, onClick: click) }
    }

    /// Once a list took it for a scroll it stays let go.
    func testAScrollEndsItForGood() throws {
        var clicks = 0
        try runComposeUiTest(size: CGSize(width: 300, height: 300)) { t in
            try t.setContent {
                Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState())) {
                    Box(Modifier.fillMaxWidth().height(100).testTag("b").clickable { clicks += 1 })
                    Box(Modifier.fillMaxWidth().height(2000))
                }
            }
            try t.onNodeWithTag("b").performTouchInput { s in
                s.down(CGPoint(x: 50, y: 80)); s.moveTo(CGPoint(x: 50, y: 20)); s.moveTo(CGPoint(x: 50, y: 80)); s.up()
            }
            try t.waitForIdle()
            XCTAssertEqual(clicks, 0)
        }
    }
}
