import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformMaterial3

/// What the file by file comparison with Compose 1.13.1 found in animation and ui-test.
@MainActor
final class CompareEngineAnimationTests: XCTestCase {
    func testAnimationStateCopyAndFinished() {
        let s = AnimationState(typeConverter: .float, initialValue: 1, initialVelocity: 2)
        XCTAssertFalse(s.isFinished)
        XCTAssertEqual(s.velocity, 2)
        let c = s.copy(value: 3, finishedTimeNanos: 5)
        XCTAssertEqual(c.value, 3)
        XCTAssertEqual(c.velocity, 2)
        XCTAssertTrue(c.isFinished)
        XCTAssertEqual(TwoWayConverter<CGPoint>.point.createZeroVectorFrom(CGPoint(x: 3, y: 4)), [0, 0])
    }

    func testConverters() {
        // Android and Linux cut it off: VectorConverters.kt, IntToVector is `{ it.value.toInt() }`. Apple rounds.
        #if os(Android) || os(Linux)
        XCTAssertEqual(TwoWayConverter<Int>.int.fromVector([2.9]), 2)
        #else
        XCTAssertEqual(TwoWayConverter<Int>.int.fromVector([2.9]), 3)
        #endif
        XCTAssertEqual(TwoWayConverter<IntOffset>.intOffset.fromVector([1.6, -1.6]), IntOffset(2, -2))
        XCTAssertEqual(TwoWayConverter<IntSize>.intSize.fromVector([1.6, -3]), IntSize(2, 0))
    }

    func testFailuresSayWhatWasThere() throws {
        try runComposeUiTest(size: CGSize(width: 300, height: 400)) { t in
            let shown = mutableStateOf(true)
            try t.setContent { Column { if shown.value { Text("a", modifier: Modifier.testTag("a")) }; Text("b") } }
            func message(_ f: () throws -> Void) -> String {
                do { try f(); return "" } catch { return "\(error)" }
            }
            XCTAssertTrue(message { try t.onNodeWithTag("none").assertExists() }.contains("could not find any"))
            XCTAssertTrue(message { try t.onAllNodes(hasText("a") || hasText("b"))[5].assertExists() }.contains("There are '2' nodes only"))
            try t.onAllNodes(hasText("a") || hasText("b"))[5].assertDoesNotExist()
            let a = t.onNodeWithTag("a")
            try a.assertExists()
            shown.value = false
            XCTAssertTrue(message { try a.assertExists() }.contains("no longer in the tree"))
            XCTAssertThrowsError(try t.waitUntil(timeoutMillis: 32) { false }) { XCTAssertTrue($0 is ComposeTimeoutException) }
        }
    }

    func testNothingSetIsItsOwnError() throws {
        try runComposeUiTest { t in XCTAssertThrowsError(try t.onNodeWithText("a").assertDoesNotExist()) }
    }

    func testFloatSpecs() {
        let tween = FloatTweenSpec(duration: 100, delay: 50, easing: .linear)
        XCTAssertEqual(tween.getValueFromNanos(100_000_000, initialValue: 0, targetValue: 10, initialVelocity: 0), 5)
        XCTAssertEqual(tween.getDurationNanos(initialValue: 0, targetValue: 10, initialVelocity: 0), 150_000_000)
        #if os(Android) || os(Linux)
        let velocity: Float = 0        // Compose takes the delay off twice: the slope 50 ms earlier, where nothing moves yet
        #else
        let velocity: Float = 100
        #endif
        XCTAssertEqual(tween.getVelocityFromNanos(100_000_000, initialValue: 0, targetValue: 10, initialVelocity: 0), velocity, accuracy: 0.01)
        let spring = FloatSpringSpec()
        XCTAssertEqual(spring.getValueFromNanos(2_000_000_000, initialValue: 0, targetValue: 1, initialVelocity: 0), 1, accuracy: 0.01)
    }

    func testSpringEstimate() {
        // Critically damped, 1 away at stiffness 1500, until within 0.01: (1 + wt)e^-wt = 0.01 at wt = 6.64.
        let ms = estimateAnimationDurationMillis(stiffness: 1500.0 as Float, dampingRatio: 1, initialVelocity: 0, initialDisplacement: 100, delta: 1)
        XCTAssertEqual(Double(ms), 171, accuracy: 2)
        XCTAssertEqual(estimateAnimationDurationMillis(stiffness: 1500.0 as Float, dampingRatio: 0, initialVelocity: 0, initialDisplacement: 1, delta: 1),
                       Int64.max / 1_000_000)
    }

    func testStateComesBackAfterSaveAndRestore() throws {
        try runComposeUiTest { t in
            var made: MutableState<Int>?
            let tester = StateRestorationTester(t)
            try tester.setContent { made = rememberSaveable { mutableStateOf(1) } }
            made!.value = 7
            let before = made!
            try tester.emulateSaveAndRestore()
            XCTAssertFalse(before === made!)
            XCTAssertEqual(made!.value, 7)
        }
    }
}
