import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

/// 6.4.13: Pencil double-tap / squeeze reach `onPencilInteraction` (routed by hover pose), and barrel roll is
/// on PointerInputChange.
@MainActor
final class PencilInteractionTests: XCTestCase {
    func testTapAndSqueezeRouting() throws {
        var taps: [String: PencilTap] = [:]
        var squeezes: [(String, PencilInteractionPhase)] = []
        try runComposeUiTest(size: CGSize(width: 300, height: 300)) { t in
            try t.setContent {
                Row {
                    Box(Modifier.size(100, 100).onPencilInteraction(onTap: { taps["a"] = $0 },
                                                                    onSqueeze: { squeezes.append(("a", $0.phase)) })) {}
                    Box(Modifier.size(100, 100).onPencilInteraction(onTap: { taps["b"] = $0 })) {}
                }
            }
            let bridge = try XCTUnwrap(t.view).pencilBridge
            // Hover pose over B (view coordinates): only B, with local coordinates.
            XCTAssertEqual(bridge.deliverTap(pose: PencilHoverPose(location: CGPoint(x: 150, y: 30)), action: .switchEraser), 1)
            XCTAssertNil(taps["a"])
            XCTAssertEqual(taps["b"]?.hoverPose?.location, CGPoint(x: 50, y: 30))
            XCTAssertEqual(taps["b"]?.preferredAction, .switchEraser)
            // No pose (pencil not hovering): every handler.
            taps = [:]
            XCTAssertEqual(bridge.deliverTap(pose: nil, action: .ignore), 2)
            XCTAssertNotNil(taps["a"]); XCTAssertNotNil(taps["b"])
            // Squeeze phases go only to squeeze handlers.
            for p in [PencilInteractionPhase.began, .changed, .ended] {
                bridge.deliverSqueeze(phase: p, pose: nil, action: .showContextualPalette)
            }
            XCTAssertEqual(squeezes.map(\.0), ["a", "a", "a"])
            XCTAssertEqual(squeezes.map(\.1), [.began, .changed, .ended])
        }
    }

    func testBarrelRollReachesPointerInput() throws {
        var rolls: [CGFloat?] = []
        try runComposeUiTest(size: CGSize(width: 200, height: 200)) { t in
            try t.setContent {
                Box(Modifier.fillMaxSize().pointerInput("roll") { scope in
                    try await scope.awaitPointerEventScope { s in
                        while true {
                            let e = try await s.awaitPointerEvent()
                            let r = e.changes.first?.rollAngle
                            await MainActor.run { rolls.append(r) }
                        }
                    }
                }) {}
            }
            let view = try XCTUnwrap(t.view)
            let id = PointerId(value: 9001)
            view.pointerDispatcher.process([.init(id: id, position: CGPoint(x: 50, y: 50), pressed: true, pressure: 0.5,
                                                  type: .stylus, altitude: 1, azimuth: 0, roll: 0.75)], uptime: 1, platform: nil)
            view.pointerDispatcher.process([.init(id: id, position: CGPoint(x: 60, y: 50), pressed: false, pressure: 0,
                                                  type: .stylus, altitude: 1, azimuth: 0, roll: 0.8)], uptime: 2, platform: nil)
            try t.waitForIdle()
            XCTAssertEqual(rolls.compactMap { $0 }, [0.75, 0.8])
        }
    }
}
