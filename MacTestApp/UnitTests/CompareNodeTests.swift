import XCTest
@testable import SwiftMultiplatform

private final class Probe: ModifierNode, UnplacedAwareModifierNode, FocusRequesterModifierNode, FocusPropertiesModifierNode, MeasuredSizeAwareModifierNode {
    var unplaced = 0, sizes: [CGSize] = [], directions = 0, may = true
    func onUnplaced() { unplaced += 1 }
    func onRemeasured(_ size: CGSize) { sizes.append(size) }
    func applyFocusProperties(_ properties: FocusProperties) { properties.canFocus = may }
    override func onLayoutDirectionChange() { directions += 1 }
}
private struct ProbeElement: ModifierNodeElement {
    let node: Probe
    static func == (a: Self, b: Self) -> Bool { a.node === b.node }
    func create() -> Probe { node }
    func update(_ node: Probe) {}
}

/// What nodes of your own can ask and hear (Compose's DelegatableNode and its neighbours).
@MainActor
final class CompareNodeTests: XCTestCase {
    func testScales() {
        XCTAssertTrue(ScaleFactor.Unspecified.isUnspecified)
        XCTAssertEqual(ScaleFactor.Unspecified.takeOrElse { ScaleFactor(1, 2) } * 2, ScaleFactor(2, 4))
        XCTAssertEqual(lerp(ScaleFactor(1, 2), ScaleFactor(3, 6), 0.5), ScaleFactor(2, 4))
        XCTAssertEqual(CGSize(width: 8, height: 9) / ScaleFactor(2, 3), CGSize(width: 4, height: 3))
        XCTAssertEqual(ContentScale.fixedScale(2), ContentScale.fixedScale(2))
        XCTAssertNotEqual(ContentScale.fixedScale(1), ContentScale.None)
        let a = ContentScale(name: "mine") { _, _ in ScaleFactor(1, 1) }, b = ContentScale(name: "mine") { _, _ in ScaleFactor(2, 2) }
        XCTAssertEqual(a, a); XCTAssertNotEqual(a, b)
        XCTAssertEqual(ToggleableState(true), .On)
    }

    func testUnplacedAndMeasured() throws {
        let probe = Probe(), shown = mutableStateOf(true), width = mutableStateOf(CGFloat(20)), rtl = mutableStateOf(false)
        try runComposeUiTest(size: CGSize(width: 200, height: 200)) { t in
            try t.setContent {
                CompositionLocalProvider(LocalLayoutDirection.provides(rtl.value ? .rtl : .ltr)) {
                    Layout(content: { Box(Modifier.size(width.value, 10).then(ProbeElement(node: probe))) }, measurePolicy: { scope, ms, c in
                        let p = ms[0].measure(Constraints(maxW: 100, maxH: 100)), on = shown.value
                        return scope.layout(100, 100) { _ in if on { p.place(x: 0, y: 0) } }
                    })
                }
            }
            try t.waitForIdle()
            XCTAssertEqual(probe.sizes, [CGSize(width: 20, height: 10)])
            width.value = 30; try t.waitForIdle()
            XCTAssertEqual(probe.sizes.last, CGSize(width: 30, height: 10))
            XCTAssertEqual(probe.unplaced, 0)
            rtl.value = true; try t.waitForIdle()
            XCTAssertEqual(probe.directions, 1)
            shown.value = false; try t.waitForIdle()
            XCTAssertEqual(probe.unplaced, 1)
        }
    }

    func testFocusFromANode() throws {
        let probe = Probe(), inner = mutableStateOf(false)
        try runComposeUiTest(size: CGSize(width: 200, height: 200)) { t in
            try t.setContent {
                Box(Modifier.size(200, 200).then(ProbeElement(node: probe))) {
                    Box(Modifier.offset(x: 50, y: 60).onFocusChanged { inner.value = $0.isFocused }.focusTarget().size(20, 20))
                }
            }
            try t.waitForIdle()
            XCTAssertTrue(probe.requestFocus()); try t.waitForIdle()
            XCTAssertTrue(inner.value)
            probe.may = false; probe.invalidateFocusProperties(); try t.waitForIdle()
            XCTAssertFalse(inner.value)
            probe.may = true
            XCTAssertFalse(probe.requestFocusForChildInLocalBounds(left: 0, top: 0, right: 40, bottom: 40))
            XCTAssertTrue(probe.requestFocusForChildInLocalBounds(left: 55, top: 65, right: 60, bottom: 70)); try t.waitForIdle()
            XCTAssertTrue(inner.value)
        }
    }
}
