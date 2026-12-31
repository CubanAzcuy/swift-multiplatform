import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

/// The Style API of foundation (Compose 1.13.1, foundation/style).
@MainActor
final class CompareStyleTests: XCTestCase {
    private final class Seen { var outer: CGSize = .zero, inner: CGSize = .zero }

    /// The sizes outside and inside a styled box around a 20 x 20 one.
    private func styled(_ state: MutableStyleState, _ style: Style, _ seen: Seen) {
        Box {
            Box(Modifier.onSizeChanged { seen.outer = $0 }.styleable(state, style).onSizeChanged { seen.inner = $0 }) {
                Box(Modifier.size(20, 20))
            }
        }
    }

    func testThenAndEquality() {
        let a = Style { $0.alpha(0.5) }, b = Style { $0.alpha(0.25) }
        XCTAssertEqual(a, a)
        XCTAssertNotEqual(a, b)
        XCTAssertEqual(a.then(b), Style(a, b))
        XCTAssertNotEqual(a.then(b), b.then(a))
        XCTAssertEqual(Style.Empty.then(a), a)
        XCTAssertTrue(Style.Empty.isEmpty)
        let c = CommonStyle { _ in }, d = CommonStyle { _ in }
        XCTAssertEqual(c.then(d), CommonStyle(c, d))
    }

    func testColorsBrushesAndPhases() {
        var a = StyleableProperties()
        a.set_backgroundColor(.red)
        a.set_backgroundBrush(.solid(.blue))
        XCTAssertFalse(a.has(StyleId.backgroundColor))
        XCTAssertTrue(a.has(StyleId.backgroundBrush))
        a.set_backgroundColor(.red)
        XCTAssertFalse(a.has(StyleId.backgroundBrush))

        var b = a
        XCTAssertEqual(a.diff(b), 0)
        b.set_width(10)
        XCTAssertEqual(a.diff(b), OuterLayoutFlag)
        b.set_widthFraction(0.5)
        XCTAssertFalse(b.has(StyleId.width))
        b = a; b.set_contentPaddingTop(1)
        XCTAssertEqual(a.diff(b), InnerLayoutFlag)
        b = a; b.set_alpha(0.5)
        XCTAssertEqual(a.diff(b), LayerFlag)
        b = a; b.set_shape(CircleShape)
        XCTAssertEqual(a.diff(b), DrawFlag | LayerFlag)
        var c = a; c.set_alpha(0.5); b = c; b.set_shape(CircleShape)
        XCTAssertEqual(c.diff(b), DrawFlag | LayerFlag)
    }

    func testValuesBetween() {
        XCTAssertEqual(Breadth.None.lerp(Breadth(10), 0.5) as? Breadth, Breadth(5))
        XCTAssertEqual(StyleFill(Color.black).lerp(StyleFill(Color.white), 0.5) as? StyleFill, StyleFill(lerp(Color.black, .white, 0.5)))
        let shadow = GraphicsShadow(radius: 10)
        XCTAssertEqual(styleLerp(Shadows.None, Shadows(shadow), 0.5), Shadows(GraphicsShadow(radius: 10, color: lerp(Color.clear, shadow.color, 0.5))))
        XCTAssertEqual(styleLerp(RoundedCornerShape(0), RoundedCornerShape(10), 0.5), RoundedCornerShape(5))
    }

    func testSizeAndPadding() throws {
        let seen = Seen(), state = MutableStyleState(nil)
        let style = Style {
            $0.externalPadding(5)
            $0.contentPadding(10)
            $0.borderWidth(2)
        }
        try runComposeUiTest(size: CGSize(width: 200, height: 200)) { t in
            try t.setContent { self.styled(state, style, seen) }
            try t.waitForIdle()
            XCTAssertEqual(seen.outer, CGSize(width: 54, height: 54))
            XCTAssertEqual(seen.inner, CGSize(width: 20, height: 20))
        }
    }

    func testLaterWinsAndStatesResolveAgain() throws {
        let seen = Seen(), source = MutableInteractionSource(), state = MutableStyleState(source)
        let wide = mutableStateOf(CGFloat(40))
        let style = Style { scope in
            scope.width(30)
            scope.width(wide.value)
            scope.height(30)
            scope.pressed { scope.width(60) }
            scope.checked { scope.height(70) }
            scope.disabled { scope.height(80) }
        }
        try runComposeUiTest(size: CGSize(width: 200, height: 200)) { t in
            try t.setContent { self.styled(state, style, seen) }
            try t.waitForIdle()
            XCTAssertEqual(seen.inner, CGSize(width: 40, height: 30))
            wide.value = 50; try t.waitForIdle()
            XCTAssertEqual(seen.inner.width, 50)
            let press = PressInteraction.Press(pressPosition: .zero)
            _ = source.tryEmit(press); try t.waitForIdle()
            XCTAssertEqual(seen.inner.width, 60)
            _ = source.tryEmit(PressInteraction.Release(press: press)); try t.waitForIdle()
            XCTAssertEqual(seen.inner.width, 50)
            state.isChecked = true; try t.waitForIdle()
            XCTAssertEqual(seen.inner.height, 70)
            state.isEnabled = false; try t.waitForIdle()
            XCTAssertEqual(seen.inner.height, 80)
        }
    }

    func testAKeyOfYourOwn() throws {
        let key = StyleStateKey<Int>(1), seen = Seen(), state = MutableStyleState(nil)
        let style = Style { scope in scope.size(CGFloat(scope.state[key] * 30)) }
        try runComposeUiTest(size: CGSize(width: 200, height: 200)) { t in
            try t.setContent { self.styled(state, style, seen) }
            try t.waitForIdle()
            XCTAssertEqual(seen.inner, CGSize(width: 30, height: 30))
            state[key] = 2; try t.waitForIdle()
            XCTAssertEqual(seen.inner, CGSize(width: 60, height: 60))
        }
    }

    func testAnimatedBetweenStates() throws {
        let seen = Seen(), state = MutableStyleState(nil)
        let style = Style { scope in
            scope.size(20)
            scope.pressed {
                scope.animate(tween(durationMillis: 400, easing: LinearEasing)) { scope.width(100) }
            }
        }
        try runComposeUiTest(size: CGSize(width: 200, height: 200)) { t in
            try t.setContent { self.styled(state, style, seen) }
            try t.waitForIdle()
            XCTAssertEqual(seen.inner.width, 20, "nothing moves at first")
            t.mainClock.autoAdvance = false
            state.isPressed = true
            t.mainClock.advanceTimeBy(200)
            XCTAssertGreaterThan(seen.inner.width, 30)
            XCTAssertLessThan(seen.inner.width, 90)
            t.mainClock.advanceTimeBy(600)
            XCTAssertEqual(seen.inner.width, 100)
            state.isPressed = false
            t.mainClock.advanceTimeBy(200)
            XCTAssertGreaterThan(seen.inner.width, 30, "back with the spec of the way there")
            XCTAssertLessThan(seen.inner.width, 90)
            t.mainClock.advanceTimeBy(600)
            XCTAssertEqual(seen.inner.width, 20)
            t.mainClock.autoAdvance = true
        }
    }

    func testResolverLayersStatesAndLocals() throws {
        let state = MutableStyleState(nil), childState = MutableStyleState(nil)
        let parent = StyleResolver(CommonStyle { scope in
            let style = Style { s in
                s.pressed { s.alpha(0.5) }
                s.alpha(0.8)
                s.contentColor(.red)
            }
            style.toCommonStyle().applyStyle(scope)
        }, state)
        let child = StyleResolver(CommonStyle { _ in }, childState)
        try runComposeUiTest(size: CGSize(width: 200, height: 200)) { t in
            try t.setContent {
                Box(Modifier.size(20, 20).styleResolver(parent)) { Box(Modifier.size(10, 10).styleResolver(child)) }
            }
            try t.waitForIdle()
            XCTAssertEqual(parent.resolve { $0.value(alphaProperty) }, 0.8)
            XCTAssertEqual(child.resolve { $0.contentColor }, .red, "a local is inherited")
            XCTAssertFalse(child.resolve { $0.isSet(alphaProperty) }, "a property is not")
            state.isPressed = true; try t.waitForIdle()
            XCTAssertEqual(parent.resolve { $0.value(alphaProperty) }, 0.5, "a state wins over what is written after it")
        }
    }
}
