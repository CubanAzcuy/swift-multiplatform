import XCTest
@testable import MetalCompose

/// The Mac look against the sizes of `docs/MAC_NATIVE_MEASUREMENTS.md`. It is drawn on the simulator, where text has the same advance at 13 pt.
@MainActor
final class MacLookTests: XCTestCase {
    private func mac(_ size: CGSize = CGSize(width: 400, height: 300), active: Bool = true, content: @escaping () -> Void, check: @escaping (ComposeUiTest) throws -> Void) throws {
        try runComposeUiTest(size: size) { t in
            try t.setContent {
                CompositionLocalProvider(LocalControlLook.provides(.mac), LocalControlActive.provides(active)) { Column(horizontalAlignment: .start, content: content) }
            }
            try check(t)
        }
    }

    func testButtonSizes() throws {
        let want: [(ControlSize, CGFloat, CGFloat)] = [(.mini, 46, 13), (.small, 55, 20), (.regular, 65, 24), (.large, 69, 28), (.extraLarge, 77, 36)]
        try mac(content: {
            for (i, w) in want.enumerated() { key(i) { Button("Button", modifier: .testTag("\(i)"), controlSize: w.0) {} } }
        }) { t in
            for (i, w) in want.enumerated() {
                let r = try t.onNodeWithTag("\(i)").getBoundsInRoot()
                XCTAssertEqual(r.width, w.1, accuracy: 1.5, "\(w.0)"); XCTAssertEqual(r.height, w.2, accuracy: 0.5, "\(w.0)")
            }
        }
    }

    func testControlSizesAndTaps() throws {
        let on = mutableStateOf(false), sw = mutableStateOf(true), count = mutableStateOf(1), tab = mutableStateOf(0), fruit = mutableStateOf("Pear")
        try mac(content: {
            Toggle("Label", isOn: on, modifier: .testTag("check"))
            Toggle("Label", isOn: sw, modifier: .testTag("switch"), style: .switch)
            Stepper("Label", value: count, modifier: .testTag("stepper"))
            SegmentedControl(selection: tab, segments: ["Day", "Week", "Month"], modifier: .testTag("segments"))
            Picker("", selection: fruit, options: ["Apple", "Pear", "Plum"], modifier: .testTag("popup")) { $0 }
            Menu("Menu", items: [], modifier: .testTag("menu"))
            Picker("Pick", selection: fruit, options: ["Apple", "Pear", "Plum"], style: .radioGroup, modifier: .testTag("radio")) { $0 }
            TextField("Name", text: Binding.constant(""), modifier: .testTag("field"))
        }) { t in
            func size(_ tag: String) throws -> CGSize { try t.onNodeWithTag(tag).getBoundsInRoot().size }
            XCTAssertEqual(try size("check").width, 54, accuracy: 1.5)
            XCTAssertEqual(try size("switch").width, 95, accuracy: 1.5); XCTAssertEqual(try size("switch").height, 24, accuracy: 0.5)
            XCTAssertEqual(try size("stepper").width, 61, accuracy: 1.5); XCTAssertEqual(try size("stepper").height, 26, accuracy: 0.5)
            for tag in ["segments", "popup", "field"] { XCTAssertEqual(try size(tag).height, 24, accuracy: 0.5, tag) }
            XCTAssertEqual(try size("popup").width, 83, accuracy: 1.5, "as wide as the widest option needs"); XCTAssertEqual(try size("menu").width, 82, accuracy: 1.5)
            XCTAssertEqual(try size("radio").height, 62, accuracy: 3)
            XCTAssertLessThan(try size("segments").width, 250, "hugs its content")

            try t.onNodeWithTag("check").performClick(); XCTAssertTrue(on.value)
            try t.onNodeWithContentDescription("Week").performClick(); XCTAssertEqual(tab.value, 1)
            try t.onNodeWithContentDescription("Plum").performClick(); XCTAssertEqual(fruit.value, "Plum")
        }
    }

    /// Accent fills are gray in an inactive window; gray buttons stay as they are.
    func testInactiveWindowTurnsAccentGray() throws {
        func middle(_ active: Bool) throws -> (Int, Int, Int) {
            var c = (0, 0, 0)
            try mac(CGSize(width: 100, height: 40), active: active, content: {
                Box(Modifier.testTag("box").size(80, 24).background(.white)) { Button("", modifier: .fillMaxSize(), style: .borderedProminent) {} }
            }) { t in
                let (px, w, h) = try XCTUnwrap(GoldenSnapshot.rgba(try t.onNodeWithTag("box").captureToImage()))
                let i = (h / 2 * w + w / 2) * 4
                c = (Int(px[i]), Int(px[i + 1]), Int(px[i + 2]))
            }
            return c
        }
        let on = try middle(true), idle = try middle(false)
        XCTAssertGreaterThan(on.2 - on.0, 150, "accent \(on)")
        XCTAssertEqual(idle.0, idle.2, accuracy: 2); XCTAssertEqual(idle.0, 235, accuracy: 3)
    }

    /// The iOS look is untouched by the Mac one: defaults keep their iOS sizes.
    func testOtherPlatformsKeepTheirLook() throws {
        try runComposeUiTest(size: CGSize(width: 400, height: 200)) { t in
            try t.setContent { Column { Button("Button", modifier: .testTag("b")) {}; Toggle("Label", isOn: Binding.constant(true), modifier: .testTag("t")) } }
            XCTAssertGreaterThan(try t.onNodeWithTag("b").getBoundsInRoot().height, 30)
            XCTAssertEqual(try t.onNodeWithTag("t").getBoundsInRoot().width, 400, accuracy: 0.5)
        }
    }
}
