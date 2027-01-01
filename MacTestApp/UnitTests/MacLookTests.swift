import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformMaterial3
@testable import SwiftMultiplatformLab

private typealias TextRange = SwiftMultiplatform.TextRange     // Carbon has one on the Mac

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

    /// `.buttonBorderShape(.circle)`: as wide as the control size is high, the symbol alone, the title as its name.
    func testRoundButtons() throws {
        let want: [(ControlSize, CGFloat)] = [(.mini, 13), (.small, 20), (.regular, 24), (.large, 28), (.extraLarge, 36)], taps = mutableStateOf(0)
        try mac(content: {
            for (i, w) in want.enumerated() {
                key(i) { Button("Play \(i)", systemImage: "play", modifier: .testTag("\(i)"), controlSize: w.0, borderShape: .circle) { taps.value += 1 } }
            }
        }) { t in
            for (i, w) in want.enumerated() {
                let r = try t.onNodeWithTag("\(i)").getBoundsInRoot()
                XCTAssertEqual(r.width, w.1, accuracy: 0.5, "\(w.0)"); XCTAssertEqual(r.height, w.1, accuracy: 0.5, "\(w.0)")
            }
            try t.onNodeWithContentDescription("Play 2").performClick(); XCTAssertEqual(taps.value, 1)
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

    /// Both designs stay available: docs/MAC_NATIVE_MEASUREMENTS.md has the tones of macOS 26.5 and of 27.3.
    func testDisabledAccentsOfBothDesigns() throws {
        func tones(_ design: MacDesign) throws -> (button: [Int], check: [Int], titleX: CGFloat) {
            var button = [0], check = [0], x: CGFloat = 0
            try mac(CGSize(width: 400, height: 300), content: {
                CompositionLocalProvider(LocalMacDesign.provides(design), LocalTint.provides(Color(0, 122 / 255, 1))) {
                    Box(Modifier.testTag("b").size(80, 24).background(.white)) { Button("", modifier: .fillMaxSize(), style: .borderedProminent, enabled: false) {} }
                    Box(Modifier.testTag("c").size(16).background(.white)) { MacCheckbox(checked: true, enabled: false, tint: Color(0, 122 / 255, 1)) }
                }
            }) { t in
                for (tag, at) in [("b", CGPoint(x: 0.5, y: 0.5)), ("c", CGPoint(x: 0.5, y: 0.12))] {
                    let (px, w, h) = try XCTUnwrap(GoldenSnapshot.rgba(try t.onNodeWithTag(tag).captureToImage()))
                    let i = (Int(CGFloat(h) * at.y) * w + Int(CGFloat(w) * at.x)) * 4, c = (0..<3).map { Int(px[i + $0]) }
                    if tag == "b" { button = c } else { check = c }
                }
            }
            try mac(content: {
                CompositionLocalProvider(LocalMacDesign.provides(design)) {
                    Alert("Hi", isPresented: Binding.constant(true), message: "A longer line of text.", actions: [AlertAction("OK")])
                }
            }) { t in try t.waitForIdle(); x = try t.onNodeWithText("Hi").getBoundsInRoot().minX }
            return (button, check, x)
        }
        func near(_ a: [Int], _ b: [Int], _ what: String) { for (x, y) in zip(a, b) { XCTAssertEqual(x, y, accuracy: 5, "\(what): \(a), native \(b)") } }
        let old = try tones(.macOS26), new = try tones(.macOS27)
        near(old.button, [146, 198, 255], "26 button"); near(new.button, [79, 163, 255], "27 button")
        near(old.check, [146, 198, 255], "26 checkbox"); near(new.check, [236, 236, 236], "27 checkbox")
        XCTAssertGreaterThan(new.titleX, old.titleX + 60, "centred since macOS 27")
        if #available(iOS 27, *) { XCTAssertEqual(MacDesign.system, .macOS27) } else { XCTAssertEqual(MacDesign.system, .macOS26) }
    }

    func testListRows() throws {
        let picked = mutableStateOf(""), wifi = mutableStateOf(false)
        try mac(CGSize(width: 300, height: 700), content: {
            List(modifier: .height(160)) { Section("Fruit") { ListRow(title: "Apple", modifier: .testTag("a")) { picked.value = "Apple" }; ListRow(title: "Pear", modifier: .testTag("b"), selected: true) }; Section("Nuts") { ListRow(title: "Almond", modifier: .testTag("nut")) } }
            List(style: .sidebar, modifier: .height(120)) { ListRow(title: "Inbox", systemImage: "tray", modifier: .testTag("side")) }
            Form(modifier: .height(200)) { Section("General") { Toggle("Wi-Fi", isOn: wifi, modifier: .testTag("wifi")); ListRow(title: "Name", value: "Mac", modifier: .testTag("name")) } }
        }) { t in
            func box(_ tag: String) throws -> CGRect { try t.onNodeWithTag(tag).getBoundsInRoot() }
            XCTAssertEqual(try box("a").height, 24, accuracy: 0.5); XCTAssertEqual(try box("b").minY - (try box("a").minY), 24, accuracy: 0.5)
            XCTAssertEqual(try box("a").minY, 38, accuracy: 0.5, "10 pt below the first header")
            XCTAssertEqual(try box("nut").minY - (try box("b").maxY), 48, accuracy: 0.5, "20 pt between sections, then the header")
            XCTAssertEqual(try box("side").height, 32, accuracy: 0.5); XCTAssertEqual(try box("side").minY, 170, accuracy: 0.5)
            XCTAssertEqual(try box("name").minY, 280 + 46 + 37, accuracy: 0.5, "a form's title, one row and its line")
            XCTAssertEqual(try box("name").height, 36, accuracy: 0.5); XCTAssertEqual(try box("name").minX, 20, accuracy: 0.5); XCTAssertEqual(try box("name").width, 260, accuracy: 0.5)
            XCTAssertEqual(try box("wifi").width, 240, accuracy: 0.5, "a form row's switch is at the far end")
            try t.onNodeWithTag("a").performClick(); XCTAssertEqual(picked.value, "Apple")
        }
    }

    func testMenus() throws {
        let fruit = mutableStateOf("Pear"), chosen = mutableStateOf(""), clicks = mutableStateOf(0)
        try mac(content: {
            Spacer(.height(60))
            Picker("", selection: fruit, options: ["Apple", "Pear", "Plum"], modifier: .testTag("popup")) { $0 }
            Menu("Menu", items: [MenuItem("Share", systemImage: "square.and.arrow.up") {}, .divider, MenuItem("Trash", systemImage: "trash") { chosen.value = "Trash" }], modifier: .testTag("menu"))
            ContextMenu(items: [MenuItem("Copy") { chosen.value = "Copy" }]) { Box(Modifier.size(100, 40).testTag("area").clickable { clicks.value += 1 }) {} }
        }) { t in
            let view = try XCTUnwrap(t.view)
            func text(_ s: String) throws -> CGRect { try t.onAllNodesWithText(s)[0].getBoundsInRoot() }
            // The other options only give the button its width: nobody reads them.
            XCTAssertThrowsError(try t.onNodeWithText("Plum").assertExists())
            // The chosen item opens over the button.
            let button = try t.onNodeWithTag("popup").getBoundsInRoot()
            try t.onNodeWithTag("popup").performClick(); try t.waitForIdle()
            XCTAssertEqual(try text("Plum").midY - button.midY, 24, accuracy: 1)
            try t.onNodeWithText("Plum").performClick(); try t.waitForIdle()
            XCTAssertEqual(fruit.value, "Plum")
            // A pull-down menu opens below; its text stands behind the icons, 24 + 11 + 24 apart.
            let pull = try t.onNodeWithTag("menu").getBoundsInRoot()
            try t.onNodeWithTag("menu").performClick(); try t.waitForIdle()
            XCTAssertEqual(try text("Share").minY - pull.maxY, 5 + 5, accuracy: 5); XCTAssertEqual(try text("Trash").midY - (try text("Share").midY), 35, accuracy: 0.6)
            try t.onNodeWithText("Trash").performClick(); try t.waitForIdle()
            XCTAssertEqual(chosen.value, "Trash")
            // Right click: the menu at the pointer, no click. Left click: only the click.
            let area = try t.onNodeWithTag("area").getBoundsInRoot(), at = CGPoint(x: area.minX + 30, y: area.minY + 10)
            func click(_ buttons: Int, _ id: Int) throws {
                func send(_ down: Bool, _ ms: Int64) {
                    view.pointerDispatcher.process([.init(id: PointerId(value: id), position: at, pressed: down, pressure: down ? 1 : 0, type: .mouse, altitude: nil, azimuth: nil)],
                                                   uptime: Int64(id) * 1000 + ms, platform: nil, buttons: PointerButtons(packedValue: buttons))
                }
                send(true, 0); try t.waitForIdle(); send(false, 50); try t.waitForIdle()
            }
            try click(1, 901); XCTAssertEqual(clicks.value, 1); XCTAssertThrowsError(try t.onNodeWithText("Copy").assertExists())
            try click(2, 902); XCTAssertEqual(clicks.value, 1)
            XCTAssertEqual(try text("Copy").minX, at.x, accuracy: 0.5, "the row starts at the pointer"); XCTAssertEqual(try text("Copy").minY, at.y + 5, accuracy: 0.5)
            try t.onNodeWithText("Copy").performClick(); try t.waitForIdle()
            XCTAssertEqual(chosen.value, "Copy")
        }
    }

    func testAlertSheetAndPopover() throws {
        let alert = mutableStateOf(true), sheet = mutableStateOf(false), popover = mutableStateOf(false), chosen = mutableStateOf(""), closed = mutableStateOf(0)
        try mac(CGSize(width: 520, height: 400), content: {
            Alert("Delete this file?", isPresented: alert, message: "You can't undo this action.",
                  actions: [AlertAction("Save") { chosen.value = "Save" }, .cancel { chosen.value = "Cancel" }, AlertAction("Don't Save") { chosen.value = "Don't" }])
            Sheet(isPresented: sheet, onDismiss: { closed.value += 1 }) { Box(Modifier.size(120, 90).testTag("sheet")) {} }
            Spacer(.height(200))
            Popover(isPresented: popover, anchor: { Box(Modifier.size(80, 24).testTag("anchor")) {} }, content: { Box(Modifier.size(100, 50).testTag("popover")) {} })
        }) { t in
            let view = try XCTUnwrap(t.view)
            func box(_ tag: String) throws -> CGRect { try t.onNodeWithTag(tag).getBoundsInRoot() }
            func text(_ s: String) throws -> CGRect { try t.onNodeWithText(s).getBoundsInRoot() }
            try t.waitForIdle()
            XCTAssertEqual(try text("Save").width, 228, accuracy: 0.5); XCTAssertEqual(try text("Save").height, 28, accuracy: 0.5)
            XCTAssertEqual(try text("Don't Save").minY - (try text("Save").minY), 34, accuracy: 0.5); XCTAssertEqual(try text("Cancel").minY - (try text("Don't Save").minY), 34, accuracy: 0.5)
            // Return presses the first button.
            let key = try XCTUnwrap(view.focusOwner.shortcuts().first { $0.input == "\r" }); key.action(); try t.waitForIdle()
            XCTAssertEqual(chosen.value, "Save"); XCTAssertFalse(alert.value)
            alert.value = true; try t.waitForIdle()
            XCTAssertTrue(view.dismissTopOverlay()); try t.waitForIdle()
            XCTAssertEqual(chosen.value, "Cancel", "Escape")

            sheet.value = true; try t.waitForIdle()
            XCTAssertEqual(try box("sheet"), CGRect(x: 200, y: 155, width: 120, height: 90), "in the middle, as large as its content")
            XCTAssertTrue(view.dismissTopOverlay()); try t.waitForIdle()
            XCTAssertFalse(sheet.value); XCTAssertEqual(closed.value, 1)

            popover.value = true; try t.waitForIdle()
            let a = try box("anchor"), p = try box("popover")
            XCTAssertEqual(p.maxY, a.minY - 11, accuracy: 0.5, "above, with its arrow between"); XCTAssertEqual(p.minX, 5, accuracy: 0.5, "kept in the window")
        }
    }

    /// Pictures of alerts like the ones of Tools/MacNative/LiveMenu.swift, and of a popover: MC_SHOTS=folder.
    func testAlertPictures() throws {
        guard let folder = ProcessInfo.processInfo.environment["MC_SHOTS"] else { throw XCTSkip("set MC_SHOTS") }
        let kinds: [(String, [AlertAction])] = [("one", [AlertAction("OK")]), ("two", [.destructive("Delete") {}, .cancel()]), ("three", [AlertAction("Save"), .cancel(), AlertAction("Don't Save")]), ("popover", [])]
        for dark in [false, true] {
            for (name, actions) in kinds {
                try mac(CGSize(width: 520, height: 432), content: {
                    CompositionLocalProvider(LocalColorScheme.provides(dark ? .dark : .light)) {
                        Box(Modifier.fillMaxSize().testTag("window").background(dark ? Color(39 / 255, 39 / 255, 37 / 255) : Color(1, 1, 1)), contentAlignment: .center) {
                            if actions.isEmpty {
                                Popover(isPresented: Binding.constant(true), anchor: { Button("Popover") {} }, content: { Text("Popover content", modifier: .padding(20)) })
                            } else {
                                Alert("Delete this file?", isPresented: Binding.constant(true), message: "You can't undo this action.", actions: actions)
                            }
                        }
                    }
                }) { t in
                    try t.waitForIdle()
                    try t.onNodeWithTag("window").captureToImage().pngData()?.write(to: URL(fileURLWithPath: "\(folder)/alert-\(name)-\(dark ? "dark" : "light").png"))
                }
            }
        }
    }

    /// What a mouse does: a click beside a slider's knob moves it there and it follows exactly; a drag over text selects it, without handles.
    func testSliderAndTextWithAMouse() throws {
        let level = mutableStateOf(0.5), text = mutableStateOf("One two three"), search = mutableStateOf("")
        let manager = Ref(Optional<SelectionManager>.none)
        try mac(CGSize(width: 480, height: 300), content: {
            Slider(value: level, modifier: .width(220).testTag("slider"))
            TextField("Name", text: text, modifier: .width(220).testTag("field"))
            SelectionContainer(.testTag("text")) { manager.value = LocalSelectionRegistrar.current; Text("Alpha beta gamma") }
            Box(Modifier.size(480, 200)) { NavigationStack { NavigationTitle("Inbox"); Searchable(text: search); Text("Body", modifier: .testTag("body")) } }
        }) { t in
            let view = try XCTUnwrap(t.view)
            var id = 300
            func drag(_ points: [CGPoint], gap: Int64 = 1000) throws {
                id += 1
                for (i, p) in (points + [points.last!]).enumerated() {
                    let down = i < points.count
                    view.pointerDispatcher.hover(at: p, uptime: 1)      // UIKit does this on a Mac, also with the button held
                    view.pointerDispatcher.process([.init(id: PointerId(value: id), position: p, pressed: down, pressure: down ? 1 : 0, type: .mouse, altitude: nil, azimuth: nil)],
                                                   uptime: Int64(id) * gap + Int64(i * 16), platform: nil, buttons: PointerButtons(packedValue: down ? 1 : 0))
                    try t.waitForIdle()
                }
            }
            // The knob is 20 wide, so its middle goes from 10 to 210.
            let s = try t.onNodeWithTag("slider").getBoundsInRoot()
            try drag([CGPoint(x: s.minX + 170, y: s.midY)]); XCTAssertEqual(level.value, 0.8, accuracy: 0.005)
            try drag([CGPoint(x: s.minX + 174, y: s.midY)]); XCTAssertEqual(level.value, 0.8, accuracy: 0.005, "a click on the knob leaves it")
            try drag([CGPoint(x: s.minX + 170, y: s.midY), CGPoint(x: s.minX + 130, y: s.midY), CGPoint(x: s.minX + 70, y: s.midY)])
            XCTAssertEqual(level.value, 0.3, accuracy: 0.005, "point for point")

            let f = try t.onNodeWithTag("field").getBoundsInRoot()
            try drag([CGPoint(x: f.minX + 7, y: f.midY), CGPoint(x: f.minX + 60, y: f.midY), CGPoint(x: f.maxX - 4, y: f.midY)])
            func selected() -> TextRange? { (view.textInputService.host.client as? TextFieldController)?.state.selection }
            XCTAssertEqual(selected().map { $0.max - $0.min }, 13)

            let r = try t.onNodeWithTag("text").getBoundsInRoot()
            try drag([CGPoint(x: r.minX + 1, y: r.midY), CGPoint(x: r.minX + 40, y: r.midY), CGPoint(x: r.maxX + 30, y: r.midY)])
            let m = try XCTUnwrap(manager.value)
            XCTAssertEqual(m.selectedTexts.map(\.text), ["Alpha beta gamma"])
            try drag([CGPoint(x: r.minX + 5, y: r.midY)], gap: 2000); XCTAssertFalse(m.isNonEmptySelection(), "a click clears")

            // The search field stands at the end of the toolbar, the page right below it.
            let q = try t.onNodeWithContentDescription("Search").getBoundsInRoot(), body = try t.onNodeWithTag("body").getBoundsInRoot()
            XCTAssertLessThan(q.maxY, body.minY); XCTAssertGreaterThan(q.minX, 280); XCTAssertEqual(body.minY - (q.midY - 26), 52, accuracy: 1)
        }
    }

    /// Clicks on the switch's track beside the knob, and a press that wanders over the segments: only where it is let go counts.
    func testSwitchTrackAndSegmentsWithAMouse() throws {
        let on = mutableStateOf(true), tab = mutableStateOf(0)
        var changes: [Int] = []
        try mac(content: {
            Toggle("Label", isOn: on, modifier: .testTag("switch"), style: .switch)
            SegmentedControl(selection: Binding(get: { tab.value }, set: { tab.value = $0; changes.append($0) }), segments: ["Day", "Week", "Month"], modifier: .testTag("segments"))
        }) { t in
            let view = try XCTUnwrap(t.view)
            var id = 400
            func press(_ points: [CGPoint]) throws {
                id += 1
                for (i, p) in (points + [points.last!]).enumerated() {
                    let down = i < points.count
                    view.pointerDispatcher.hover(at: p, uptime: 1)      // UIKit does this on a Mac, also with the button held
                    view.pointerDispatcher.process([.init(id: PointerId(value: id), position: p, pressed: down, pressure: down ? 1 : 0, type: .mouse, altitude: nil, azimuth: nil)],
                                                   uptime: Int64(id) * 1000 + Int64(i * 16), platform: nil, buttons: PointerButtons(packedValue: down ? 1 : 0))
                    try t.waitForIdle()
                }
            }
            // The track is the last 54 pt; on, the knob takes its right 34.
            let s = try t.onNodeWithTag("switch").getBoundsInRoot()
            try press([CGPoint(x: s.maxX - 48, y: s.midY)]); XCTAssertFalse(on.value, "the track beside the knob turns it off")
            try press([CGPoint(x: s.maxX - 6, y: s.midY)]); XCTAssertTrue(on.value, "and on")
            try press([CGPoint(x: s.maxX - 16, y: s.midY)]); XCTAssertFalse(on.value, "the knob too")

            func middle(_ name: String) throws -> CGPoint { let r = try t.onNodeWithContentDescription(name).getBoundsInRoot(); return CGPoint(x: r.midX, y: r.midY) }
            let day = try middle("Day"), week = try middle("Week"), month = try middle("Month")
            try press([day, week, month]); XCTAssertEqual(changes, [2])
            try press([month, CGPoint(x: week.x, y: week.y + 60)]); XCTAssertEqual(changes, [2], "let go outside, nothing changes")
        }
    }

    /// The switch and the slider while held: MC_SHOTS=folder.
    func testHeldKnobPictures() throws {
        guard let folder = ProcessInfo.processInfo.environment["MC_SHOTS"] else { throw XCTSkip("set MC_SHOTS") }
        try mac(CGSize(width: 340, height: 110), content: {
            CompositionLocalProvider(LocalColorScheme.provides(.dark)) {
                Column(Modifier.fillMaxSize().testTag("window").background(Mac.ground(true)).padding(20), spacing: 20) {
                    Toggle("Label", isOn: Binding.constant(true), modifier: .testTag("switch"), style: .switch)
                    Slider(value: Binding.constant(0.6), modifier: .width(300).testTag("slider"))
                }
            }
        }) { t in
            let view = try XCTUnwrap(t.view), s = try t.onNodeWithTag("switch").getBoundsInRoot(), l = try t.onNodeWithTag("slider").getBoundsInRoot()
            view.pointerDispatcher.process([CGPoint(x: s.maxX - 16, y: s.midY), CGPoint(x: l.minX + 178, y: l.midY)].enumerated().map { i, p in
                .init(id: PointerId(value: 800 + i), position: p, pressed: true, pressure: 1, type: .mouse, altitude: nil, azimuth: nil)
            }, uptime: 5000, platform: nil, buttons: PointerButtons(packedValue: 1))
            try t.waitForIdle()
            try t.onNodeWithTag("window").captureToImage().pngData()?.write(to: URL(fileURLWithPath: "\(folder)/held.png"))
        }
    }

    /// The Mac's knobs turn to glass a little larger than themselves, keep their shape while they move and settle without a swing.
    func testMacKnobsDontWobble() throws {
        let slider = LiquidLensConfig.macKnob(Mac.sliderKnob, slider: true), sw = LiquidLensConfig.macKnob(Mac.switchKnob(.regular), slider: false)
        XCTAssertEqual(slider.rect(center: .zero, restSize: Mac.sliderKnob, lift: 1, elongation: 0).size, CGSize(width: 25, height: 20))
        let r = sw.rect(center: .zero, restSize: Mac.switchKnob(.regular), lift: 1, elongation: 0).size
        XCTAssertEqual(r.width, 50, accuracy: 0.5); XCTAssertEqual(r.height, 30, accuracy: 0.5)
        for c in [slider, sw] {
            for v in [-3000, -200, 0, 200, 3000] as [Float] { XCTAssertEqual(c.stretch(for: v), 0) }
            for d in [-80, 0, 80] as [CGFloat] { XCTAssertEqual(c.overpull(for: d), 0) }
        }
    }

    /// The test app's touch page: two fingers are two rings, and lifting them empties the pad.
    func testTouchPageShowsEveryFinger() throws {
        try runComposeUiTest(size: CGSize(width: 390, height: 800)) { t in
            try t.setContent { TouchScreen() }
            let pad = try t.onNodeWithTag("pad").getBoundsInRoot(), view = try XCTUnwrap(t.view)
            func send(_ down: [Bool], _ ms: Int64) throws {
                view.pointerDispatcher.process(down.enumerated().map { i, d in
                    .init(id: PointerId(value: 40 + i), position: CGPoint(x: pad.minX + 60 + CGFloat(i) * 120, y: pad.midY), pressed: d, pressure: d ? 0.5 : 0, type: .touch, altitude: nil, azimuth: nil)
                }, uptime: ms, platform: nil)
                try t.waitForIdle()
            }
            try send([true], 1000); try send([true, true], 1016)
            try t.onNodeWithText("2 now, 2 at most").assertExists()
            try send([false, false], 1100)
            try t.onNodeWithText("0 now, 2 at most").assertExists()
        }
    }

    /// Fields with a password and with selected text: MC_SHOTS=folder.
    /// AppKit's ring around the field with the keys: 3 pt outside its bounds, the page 4 pt out untouched; gone at once with the focus.
    func testFocusRing() throws {
        for active in [true, false] {
            let text = mutableStateOf("Text"), search = mutableStateOf(""), on = FocusRequester(), find = FocusRequester()
            try runComposeUiTest(size: CGSize(width: 240, height: 120)) { t in
                try t.setContent {
                    CompositionLocalProvider(LocalControlLook.provides(.mac), LocalControlActive.provides(active), LocalColorScheme.provides(.dark)) {
                        Column(Modifier.fillMaxSize().testTag("window").background(Mac.ground(true)).padding(20), spacing: 30) {
                            Box(Modifier.testTag("field").focusRequester(on)) { TextField("Name", text: text) }
                            Box(Modifier.testTag("search").focusRequester(find)) { SearchField(text: search) }
                        }
                    }
                }
                func blue(_ tag: String, _ out: CGFloat) throws -> Int {
                    let f = try t.onNodeWithTag(tag).getBoundsInRoot(), (px, w, h) = try XCTUnwrap(GoldenSnapshot.rgba(try t.onNodeWithTag("window").captureToImage()))
                    let k = CGFloat(h) / 120, i = (Int((f.minY - out) * k) * w + Int(f.midX * k)) * 4
                    return Int(px[i + 2]) - Int(px[i])
                }
                try t.waitForIdle()
                XCTAssertLessThan(try blue("field", 2), 10)
                on.requestFocus(); try t.waitForIdle()
                if active { XCTAssertEqual(try blue("field", 2), 106, accuracy: 8) } else { XCTAssertLessThan(try blue("field", 2), 10) }
                XCTAssertLessThan(try blue("field", 4), 10)
                find.requestFocus(); try t.waitForIdle()
                XCTAssertLessThan(try blue("field", 2), 10, "left behind")
                if active { XCTAssertEqual(try blue("search", 2), 106, accuracy: 8) } else { XCTAssertLessThan(try blue("search", 2), 10) }
            }
        }
    }

    /// `ControlMaterial.glass`: the selector as wide as its labels, switched by a click and by dragging the selection; other controls keep their size.
    func testGlassMaterial() throws {
        let pick = mutableStateOf(0)
        var sizes: [ControlMaterial: [CGSize]] = [:]
        for material in [ControlMaterial.automatic, .glass] {
            pick.value = 0
            try mac(CGSize(width: 400, height: 200), active: true, content: {
                CompositionLocalProvider(LocalControlMaterial.provides(material)) {
                    SegmentedControl(selection: pick, segments: ["One", "Two", "Three"], modifier: .testTag("pick"))
                    Button("Button", modifier: .testTag("button")) {}
                    TextField("Name", text: mutableStateOf("Text"), modifier: .testTag("field"))
                }
            }) { t in
                sizes[material] = try ["button", "field"].map { try t.onNodeWithTag($0).getBoundsInRoot().size }
                let view = try XCTUnwrap(t.view), f = try t.onNodeWithTag("pick").getBoundsInRoot()
                XCTAssertEqual(f.height, 24); XCTAssertLessThan(f.width, 220); XCTAssertGreaterThan(f.width, 120)
                if material == .glass { XCTAssertEqual(f.width.truncatingRemainder(dividingBy: 3), 0, accuracy: 1.01); XCTAssertGreaterThan(f.width, 3 * 24 + 3 * 30, "room for Three in every part") }
                var id = 5000
                func mouse(_ shares: [CGFloat]) throws {
                    id += 1
                    for (i, x) in (shares + [shares.last!]).enumerated() {
                        let p = CGPoint(x: f.minX + f.width * x, y: f.midY), down = i < shares.count
                        view.pointerDispatcher.hover(at: p, uptime: 1)
                        view.pointerDispatcher.process([.init(id: PointerId(value: id), position: p, pressed: down, pressure: down ? 1 : 0, type: .mouse, altitude: nil, azimuth: nil)],
                                                         uptime: Int64(id) * 1000 + Int64(i * 50), platform: nil, buttons: PointerButtons(packedValue: down ? 1 : 0))
                        try t.waitForIdle()
                    }
                }
                try mouse([0.9]); XCTAssertEqual(pick.value, 2, "click, \(material)")
                try mouse([0.9, 0.7, 0.4, 0.1]); XCTAssertEqual(pick.value, 0, "drag, \(material)")
            }
        }
        XCTAssertEqual(sizes[.glass], sizes[.automatic])
    }

    func testFieldPictures() throws {
        guard let folder = ProcessInfo.processInfo.environment["MC_SHOTS"] else { throw XCTSkip("set MC_SHOTS") }
        for dark in [false, true] {
            try runComposeUiTest(size: CGSize(width: 200, height: 120)) { t in
                let word = mutableStateOf("Text"), empty = mutableStateOf("")
                try t.setContent {
                    CompositionLocalProvider(LocalControlLook.provides(.mac), LocalControlActive.provides(true), LocalColorScheme.provides(dark ? .dark : .light)) {
                        Column(Modifier.fillMaxSize().testTag("window").background(Mac.ground(dark)).padding(8), spacing: 10) {
                            SecureField("Password", text: word); TextField("Name", text: word, modifier: .testTag("field")); SearchField(text: empty)
                        }
                    }
                }
                let view = try XCTUnwrap(t.view), f = try t.onNodeWithTag("field").getBoundsInRoot()
                for (i, down) in [true, false, true, false].enumerated() {
                    view.pointerDispatcher.process([.init(id: PointerId(value: 700 + i / 2), position: CGPoint(x: f.minX + 15, y: f.midY), pressed: down, pressure: down ? 1 : 0, type: .mouse, altitude: nil, azimuth: nil)],
                                                     uptime: 9000 + Int64(i * 60), platform: nil, buttons: PointerButtons(packedValue: down ? 1 : 0))
                    try t.waitForIdle()
                }
                try t.onNodeWithTag("window").captureToImage().pngData()?.write(to: URL(fileURLWithPath: "\(folder)/fields-\(dark ? "dark" : "light").png"))
            }
        }
    }

    func testTabsAndToolbar() throws {
        let tab = mutableStateOf(0), taps = mutableStateOf(0)
        try mac(CGSize(width: 480, height: 300), content: {
            TabView(selection: tab) {
                Tab("General", systemImage: "gear") {
                    NavigationStack { NavigationTitle("Inbox"); ToolbarItems(trailing: { ToolbarButton(systemImage: "trash") { taps.value += 1 } }); Box(Modifier.fillMaxSize().testTag("page")) {} }
                }
                Tab("Accounts", systemImage: "person") { Box(Modifier.fillMaxSize().testTag("accounts")) {} }
            }
        }) { t in
            try t.waitForIdle()
            func box(_ tag: String) throws -> CGRect { try t.onNodeWithTag(tag).getBoundsInRoot() }
            let general = try t.onNodeWithContentDescription("General").getBoundsInRoot(), accounts = try t.onNodeWithContentDescription("Accounts").getBoundsInRoot()
            // A capsule of 36 in the toolbar of 52, the segments 4 in.
            XCTAssertEqual(general.minY, 12, accuracy: 0.5); XCTAssertEqual(general.height, 28, accuracy: 0.5)
            XCTAssertEqual((general.minX + accounts.maxX) / 2, 240, accuracy: 1, "centered"); XCTAssertEqual(general.width, 81, accuracy: 2)
            // The tabs stand in the page's own toolbar, whose title is on the left; there is no large title.
            XCTAssertEqual(try box("page").minY, 52, accuracy: 0.5)
            XCTAssertEqual(try t.onNodeWithText("Inbox").getBoundsInRoot().minX, 20, accuracy: 1)
            try t.onNodeWithContentDescription("Accounts").performClick(); try t.waitForIdle()
            XCTAssertEqual(tab.value, 1); XCTAssertEqual(try box("accounts"), CGRect(x: 0, y: 52, width: 480, height: 248), "a page without a toolbar begins below the tabs too")
        }
    }

    /// A real click, not the semantics action: what lies over the tabs would take it.
    func testTabsTakeAClick() throws {
        for (bar, rows) in [(false, false), (true, false), (true, true)] {
            let tab = mutableStateOf(0)
            try mac(CGSize(width: 480, height: 300), content: {
                TabView(selection: tab, tabBarMinimizeBehavior: .onScrollDown) {
                    Tab("General", systemImage: "gear") {
                        if bar { NavigationStack { NavigationTitle("Inbox"); if rows { List { ListRow(title: "One"); ListRow(title: "Two") } } else { Box(Modifier.fillMaxSize()) {} } } } else { Box(Modifier.fillMaxSize()) {} }
                    }
                    Tab("Accounts", systemImage: "person") { Box(Modifier.fillMaxSize()) {} }
                }
            }) { t in
                try t.waitForIdle()
                let f = try t.onNodeWithContentDescription("Accounts").getBoundsInRoot(), view = t.view!
                XCTAssertTrue(view.takesTitlebarClick(at: CGPoint(x: f.midX, y: f.midY)))
                XCTAssertFalse(view.takesTitlebarClick(at: CGPoint(x: 120, y: 26)), "empty toolbar moves the window")
                let path = view.rootNode.pointerHitPath(CGPoint(x: f.midX, y: f.midY)).map { "\($0.kind)".prefix(70) }
                for down in [true, false] {
                    view.pointerDispatcher.process([.init(id: PointerId(value: 900), position: CGPoint(x: f.midX, y: f.midY), pressed: down, pressure: down ? 1 : 0, type: .mouse, altitude: nil, azimuth: nil)],
                                                   uptime: down ? 9000 : 9080, platform: nil, buttons: PointerButtons(packedValue: down ? 1 : 0))
                    try t.waitForIdle()
                }
                XCTAssertEqual(tab.value, 1, "bar \(bar) rows \(rows): \(path)")
            }
        }
    }

    func testSidebar() throws {
        try mac(CGSize(width: 600, height: 400), content: {
            Box(Modifier.fillMaxSize()) {
                NavigationSplitView(sidebar: {
                    List(style: .sidebar) { Section("Mail") {
                        ListRow(title: "Inbox", systemImage: "tray", selected: true) {}
                        ListRow(title: "Sent", systemImage: "paperplane") {}
                        ListRow(title: "Trash", systemImage: "trash") {}
                    } }
                }, detail: {
                    NavigationTitle("Letters"); ToolbarItems(trailing: { ToolbarButton(systemImage: "trash") {}; ToolbarButton("Edit") {} })
                    Box(Modifier.fillMaxSize().testTag("detail"), contentAlignment: .center) { Text("The detail") }
                })
            }
        }) { t in
            try t.waitForIdle()
            func text(_ s: String) throws -> CGRect { try t.onNodeWithText(s).getBoundsInRoot() }
            // Measured in a window of SwiftUI's: the first row's middle at 87, 32 pt from row to row.
            XCTAssertEqual(try text("Mail").maxY, 71, accuracy: 0.5, "the first row starts here")
            XCTAssertEqual(try text("Inbox").midY, 87, accuracy: 1)
            XCTAssertEqual(try text("Sent").midY - text("Inbox").midY, 32, accuracy: 0.5)
            let detail = try t.onNodeWithTag("detail").getBoundsInRoot()
            XCTAssertEqual(detail.minX, 148, accuracy: 0.5); XCTAssertEqual(detail.minY, 52, accuracy: 0.5)
            XCTAssertEqual(try t.onNodeWithContentDescription("Hide Sidebar").getBoundsInRoot().midX, MacDesign.system == .macOS27 ? 122 : 125, accuracy: 1)
            try t.onNodeWithContentDescription("Hide Sidebar").performClick(); try t.waitForIdle()
            XCTAssertEqual(try t.onNodeWithTag("detail").getBoundsInRoot(), CGRect(x: 0, y: 52, width: 600, height: 348))
            XCTAssertGreaterThan(try text("Letters").minX, 50, "after the button that brings the sidebar back")
        }
    }

    /// A NavigationStack inside a split view's column is that column's stack: the same places and one bar, as without it.
    func testColumnWithAStackOfItsOwn() throws {
        func side() { NavigationTitle("Films"); List(style: .sidebar) { ListRow(title: "Favorites", modifier: .testTag("row")) {} } }
        func page() { NavigationTitle("Letters"); ToolbarItems(trailing: { ToolbarButton("Edit") {} }); Box(Modifier.fillMaxSize().testTag("detail")) {} }
        for (look, size) in [(ControlLook.mac, CGSize(width: 800, height: 500)), (.iOS, CGSize(width: 1180, height: 820)), (.iOS, CGSize(width: 390, height: 800))] {
            for style in [NavigationSplitViewStyle.automatic, .window] {
                var plain: [String: CGRect] = [:]
                for own in [false, true] {
                    let path = mutableStateOf([Int]())
                    try runComposeUiTest(size: size) { t in
                        try t.setContent {
                            CompositionLocalProvider(LocalControlLook.provides(look)) {
                                NavigationSplitView(style: style, sidebar: {
                                    if own { NavigationStack(path: path, root: side, destination: { Text("Page \($0)") }) } else { side() }
                                }, detail: {
                                    if own { NavigationStack(path: path, root: page, destination: { Text("Page \($0)") }) } else { page() }
                                })
                            }
                        }
                        try t.waitForIdle()
                        var places: [String: CGRect] = [:]
                        for tag in ["row", "detail"] { places[tag] = try? t.onNodeWithTag(tag).getBoundsInRoot() }
                        // Throws where there are two of them.
                        for name in ["Hide Sidebar", "Show Sidebar"] { places[name] = try? t.onNodeWithContentDescription(name).getBoundsInRoot() }
                        for text in ["Films", "Letters", "Edit"] { places[text] = try? t.onNodeWithText(text).getBoundsInRoot() }
                        XCTAssertNotNil(places["row"], "\(look) \(size) \(style)")
                        if own { XCTAssertEqual(places, plain, "\(look) \(size) \(style)") } else { plain = places }
                    }
                }
            }
        }
    }

    /// A list's selection is the accent while the list has the keys, and gray while a field or another list has them. A click on a row takes them.
    func testSelectionTurnsGrayWithoutTheKeys() throws {
        for (design, follows) in [(MacDesign.macOS27, true), (.macOS26, false)] {
            let focus = FocusRequester(), text = mutableStateOf("Text")
            try mac(content: {
                CompositionLocalProvider(LocalMacDesign.provides(design)) {
                    List(style: .sidebar, modifier: .height(90)) { ListRow(title: "One", modifier: .testTag("one"), selected: true, onClick: {}); ListRow(title: "Two", onClick: {}) }
                    LazyList([0, 1], id: { $0 }, style: .inset, modifier: .height(90)) { i in ListRow(title: "Lazy \(i)", modifier: .testTag("lazy \(i)"), selected: i == 0, onClick: {}) }
                    TextField("Name", text: text, modifier: Modifier.width(120).focusRequester(focus))
                }
            }) { t in
                func blue(_ tag: String) throws -> Bool {
                    try t.waitForIdle()
                    let (px, w, h) = try XCTUnwrap(GoldenSnapshot.rgba(try t.onNodeWithTag(tag).captureToImage())), i = (h / 2 * w + w * 3 / 4) * 4
                    return Int(px[i + 2]) - Int(px[i]) > 60
                }
                XCTAssertTrue(try blue("one")); XCTAssertTrue(try blue("lazy 0"))
                focus.requestFocus()
                XCTAssertEqual(try blue("one"), !follows, "the field has the keys"); XCTAssertEqual(try blue("lazy 0"), !follows)
                try t.onNodeWithText("Two").performClick()
                XCTAssertTrue(try blue("one"), "a click takes them back"); XCTAssertEqual(try blue("lazy 0"), !follows, "one list has them")
                try t.onNodeWithTag("lazy 1").performClick()
                XCTAssertEqual(try blue("one"), !follows); XCTAssertTrue(try blue("lazy 0"))
            }
        }
    }

    /// The sidebar of macOS 27 reaches the window's edges; the one of macOS 26 is a panel 8 pt in. The detail begins at the same place.
    func testSidebarOfBothDesigns() throws {
        for design in [MacDesign.macOS26, .macOS27] {
            try mac(CGSize(width: 600, height: 400), content: {
                CompositionLocalProvider(LocalMacDesign.provides(design)) {
                    Box(Modifier.fillMaxSize().testTag("window")) {
                        NavigationSplitView(sidebar: { List(style: .sidebar) { Section("Mail") { ListRow(title: "Inbox", systemImage: "tray") {} } } },
                                            detail: { Box(Modifier.fillMaxSize().testTag("detail").background(Color(1, 0, 0))) {} })
                    }
                }
            }) { t in
                try t.waitForIdle()
                XCTAssertEqual(try t.onNodeWithText("Mail").getBoundsInRoot().maxY, 71, accuracy: 0.5)
                XCTAssertEqual(try t.onNodeWithTag("detail").getBoundsInRoot().minX, 148, accuracy: 0.5)
                let b = try t.onNodeWithContentDescription("Hide Sidebar").getBoundsInRoot()
                XCTAssertEqual(b.midX, design == .macOS27 ? 122 : 125, accuracy: 1); XCTAssertEqual(b.midY, 26, accuracy: 1)
                let (px, w, h) = try XCTUnwrap(GoldenSnapshot.rgba(try t.onNodeWithTag("window").captureToImage()))
                let k = CGFloat(w) / 600, column = (0..<8).map { Int(px[(h / 2 * w + Int((CGFloat($0) + 0.5) * k)) * 4]) }
                // The panel's tone up to the edge; before, its shadow gets darker towards it.
                if design == .macOS27 { XCTAssertEqual(Set(column), [250]) } else { XCTAssertGreaterThan(column[0], column[7], "\(column)") }
            }
        }
    }

    #if targetEnvironment(macCatalyst)
    /// A page with a bar of its own: the window's empty toolbar hides in full screen, and the window gets its setting back.
    func testTheToolbarUnderAPagesBarHidesInFullScreen() throws {
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        // Not XCTUnwrap: a generic over UITitlebar needs its class symbol, which the test bundle does not link.
        guard let bar = scene.titlebar else { throw XCTSkip("The window has no title bar") }
        let window = try XCTUnwrap(scene.windows.first)
        let view = try XCTUnwrap(ComposeView(content: {}))
        view.frame = window.bounds
        window.addSubview(view)
        defer { view.removeFromSuperview() }
        let before = bar.autoHidesToolbarInFullScreen, chrome = MacWindowChrome.of(view)
        chrome.claimTitlebar(1)
        XCTAssertTrue(chrome.ownsTitlebar)
        XCTAssertTrue(bar.autoHidesToolbarInFullScreen)
        chrome.claimTitlebar(-1)
        XCTAssertEqual(bar.autoHidesToolbarInFullScreen, before)
    }
    #endif

    /// macOS 27: a press on a toolbar's glass lights it up around the pointer and makes it grow by 3 pt; macOS 26 only veils the button. With MC_SHOTS=folder also the picture.
    func testToolbarPressOfBothDesigns() throws {
        for (design, dark) in [(MacDesign.macOS26, true), (.macOS27, true), (.macOS27, false)] {
            try mac(CGSize(width: 260, height: 80), active: true, content: {
                CompositionLocalProvider(LocalMacDesign.provides(design), LocalColorScheme.provides(dark ? .dark : .light)) {
                    Box(Modifier.fillMaxSize().testTag("window").background(Mac.ground(dark)), contentAlignment: .center) {
                        Box(Modifier.testTag("group")) { MacToolbarGroup { ToolbarButton(systemImage: "plus") {}; ToolbarButton(systemImage: "minus") {}; ToolbarButton(systemImage: "gear") {} } }
                    }
                }
            }) { t in
                let view = try XCTUnwrap(t.view), f = try t.onNodeWithTag("group").getBoundsInRoot()
                /// Brightness (0...1) a third of a button right of the group's start, near its end, and just above it.
                func look(_ name: String) throws -> [CGFloat] {
                    let image = try t.onNodeWithTag("window").captureToImage()
                    if let folder = ProcessInfo.processInfo.environment["MC_SHOTS"] { try image.pngData()?.write(to: URL(fileURLWithPath: "\(folder)/tool-\(design)-\(dark ? "dark" : "light")-\(name).png")) }
                    let cg = try XCTUnwrap(image.cgImage), k = CGFloat(cg.width) / 260
                    var px = [UInt8](repeating: 0, count: cg.width * cg.height * 4)
                    CGContext(data: &px, width: cg.width, height: cg.height, bitsPerComponent: 8, bytesPerRow: cg.width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
                        .draw(cg, in: CGRect(x: 0, y: 0, width: cg.width, height: cg.height))
                    return [CGPoint(x: f.minX + 7, y: f.midY), CGPoint(x: f.maxX - 7, y: f.midY), CGPoint(x: f.midX, y: f.minY - 0.25)].map { q in
                        CGFloat(px[(Int(q.y * k) * cg.width + Int(q.x * k)) * 4 + 1]) / 255
                    }
                }
                func mouse(_ x: CGFloat, _ down: Bool, _ ms: Int64) throws {
                    let p = CGPoint(x: x, y: f.midY)
                    view.pointerDispatcher.process([.init(id: PointerId(value: 31), position: p, pressed: down, pressure: down ? 1 : 0, type: .mouse, altitude: nil, azimuth: nil)],
                                                   uptime: ms, platform: nil, buttons: PointerButtons(packedValue: down ? 1 : 0))
                    try t.waitForIdle()
                }
                let rest = try look("rest")
                try mouse(f.minX + 18, true, 100)
                let held = try look("held")
                try mouse(f.maxX - 18, true, 200)
                let moved = try look("moved")
                try mouse(f.maxX - 18, false, 300)
                let after = try look("after")
                for (a, b) in zip(rest, after) { XCTAssertEqual(a, b, accuracy: 0.012, "back as before, \(design)") }
                XCTAssertGreaterThan(zip(rest, held).map { abs($0 - $1) }.max() ?? 0, 0.01, "a press shows, \(design), dark \(dark)")
                guard design == .macOS27 else {
                    XCTAssertEqual(held[1], rest[1], accuracy: 0.004); XCTAssertEqual(held[2], rest[2], accuracy: 0.004)
                    return
                }
                if dark {
                    XCTAssertEqual(held[0] - rest[0], 0.17, accuracy: 0.04, "veil and light")
                    XCTAssertEqual(held[1] - rest[1], 0.05, accuracy: 0.02, "the light reaches the other end")
                    XCTAssertGreaterThan(moved[1] - rest[1], 0.08, "it follows the pointer")
                }
                if dark { XCTAssertGreaterThan(held[2] - rest[2], 0.05, "it grew past its edge") }
            }
        }
    }

    /// macOS 27, dark: a held prominent button turns 14 % whiter, tinted glass glows in its own colour, under the light at the pointer.
    func testHeldAccentButtons() throws {
        for (style, glows) in [(ButtonStyle.filled, false), (.glassProminent, true)] {
            try mac(CGSize(width: 160, height: 60), active: true, content: {
                CompositionLocalProvider(LocalMacDesign.provides(.macOS27), LocalColorScheme.provides(.dark), LocalTint.provides(Color(0, 0.48, 1))) {
                    Box(Modifier.fillMaxSize().testTag("window").background(Mac.ground(true)), contentAlignment: .center) { Button("Button", modifier: .testTag("button"), style: style) {} }
                }
            }) { t in
                let view = try XCTUnwrap(t.view), f = try t.onNodeWithTag("button").getBoundsInRoot()
                func body() throws -> [CGFloat] {
                    let cg = try XCTUnwrap(try t.onNodeWithTag("window").captureToImage().cgImage), k = CGFloat(cg.width) / 160
                    var px = [UInt8](repeating: 0, count: cg.width * cg.height * 4)
                    CGContext(data: &px, width: cg.width, height: cg.height, bitsPerComponent: 8, bytesPerRow: cg.width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
                        .draw(cg, in: CGRect(x: 0, y: 0, width: cg.width, height: cg.height))
                    let i = (Int(f.midY * k) * cg.width + Int((f.minX + 6) * k)) * 4
                    return (0..<3).map { CGFloat(px[i + $0]) / 255 }
                }
                func mouse(_ down: Bool, _ ms: Int64) throws {
                    view.pointerDispatcher.process([.init(id: PointerId(value: 41), position: CGPoint(x: f.midX, y: f.midY), pressed: down, pressure: down ? 1 : 0, type: .mouse, altitude: nil, azimuth: nil)],
                                                   uptime: ms, platform: nil, buttons: PointerButtons(packedValue: down ? 1 : 0))
                    try t.waitForIdle()
                }
                let rest = try body(); try mouse(true, 100)
                let held = try body(); try mouse(false, 300)
                let white = glows ? held[0] - rest[0] : 0      // the light: AppKit has it in toolbars only
                if glows { XCTAssertGreaterThan(white, 0.02); XCTAssertLessThan(white, 0.25) } else { XCTAssertEqual(held[0] - rest[0], 0.14, accuracy: 0.02, "red, \(style)") }
                XCTAssertEqual(held[1] - rest[1] - white, glows ? 0.086 : 0.07, accuracy: 0.02, "green, \(style)")
                XCTAssertEqual(try body(), rest)
            }
        }
    }

    /// The controls of Tools/MacNative/LivePress.swift in the same places, to lay beside its rest-dark.png and rest-light.png: MC_SHOTS=folder.
    func testPressWindowPictures() throws {
        guard let folder = ProcessInfo.processInfo.environment["MC_SHOTS"] else { throw XCTSkip("set MC_SHOTS") }
        for (design, dark) in [(MacDesign.macOS27, true), (.macOS27, false), (.macOS26, true)] {
            func at(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat? = nil, _ what: @escaping () -> Void) { Box(w.map { Modifier.offset(x: x, y: y).width($0) } ?? Modifier.offset(x: x, y: y)) { what() } }
            try mac(CGSize(width: 640, height: 498), active: true, content: {
                CompositionLocalProvider(LocalMacDesign.provides(design), LocalColorScheme.provides(dark ? .dark : .light)) {
                    Box(Modifier.fillMaxSize().testTag("window").background(dark ? Color(31 / 255, 32 / 255, 38 / 255) : Color(1, 1, 1))) {
                        at(552, 8) { Row(spacing: 8) { for i in ["plus", "trash"] { key(i) { MacToolbarGroup { ToolbarButton(systemImage: i) {} } } } } }
                        at(20, 118) { Button("Push") {} }; at(20, 158) { Button("Prominent", style: .filled) {} }
                        at(20, 198) { Button("Glass", style: .glass) {} }; at(20, 238) { Button("Tinted", style: .glassProminent) {} }
                        at(20, 278) { Button("Large", controlSize: .large) {} }; at(20, 328) { Button("Large glass", style: .glass, controlSize: .large) {} }
                        at(220, 118, 150) { TextField("Name", text: mutableStateOf("Text")) }; at(220, 158, 150) { TextField("Name", text: mutableStateOf("")) }
                        at(220, 198, 150) { SearchField(text: mutableStateOf("")) }
                        at(400, 118, 220) { Box(.height(150)) { List(style: .inset) { for i in 0..<5 { key(i) { ListRow(title: ["Apple", "Pear", "Plum", "Cherry", "Quince"][i], selected: i == 1) {} } } } } }
                        at(400, 288, 220) { Box(.height(150)) { List(style: .sidebar) { for i in 0..<5 { key(i) { ListRow(title: ["Apple", "Pear", "Plum", "Cherry", "Quince"][i], selected: i == 1) {} } } } } }
                    }
                }
            }) { t in
                try t.waitForIdle()
                try t.onNodeWithTag("window").captureToImage().pngData()?.write(to: URL(fileURLWithPath: "\(folder)/press-\(design)-\(dark ? "dark" : "light").png"))
            }
        }
    }

    /// A window with tabs and a toolbar: MC_SHOTS=folder.
    func testWindowPictures() throws {
        guard let folder = ProcessInfo.processInfo.environment["MC_SHOTS"] else { throw XCTSkip("set MC_SHOTS") }
        for dark in [false, true] {
            try mac(CGSize(width: 480, height: 300), content: {
                CompositionLocalProvider(LocalColorScheme.provides(dark ? .dark : .light)) {
                    Box(Modifier.fillMaxSize().testTag("window").background(Mac.ground(dark))) {
                        TabView {
                            Tab("General", systemImage: "gear") {
                                NavigationStack {
                                    NavigationTitle("Inbox"); ToolbarItems(leading: { ToolbarButton(systemImage: "chevron.left") {} }, trailing: { ToolbarButton(systemImage: "trash") {}; ToolbarButton("Edit") {} })
                                    Box(Modifier.fillMaxSize(), contentAlignment: .center) { Text("General settings") }
                                }
                            }
                            Tab("Accounts", systemImage: "person") {}
                            Tab("Advanced", systemImage: "star") {}
                        }
                    }
                }
            }) { t in
                try t.waitForIdle()
                try t.onNodeWithTag("window").captureToImage().pngData()?.write(to: URL(fileURLWithPath: "\(folder)/window-\(dark ? "dark" : "light").png"))
            }
            try mac(CGSize(width: 760, height: 460), content: {
                CompositionLocalProvider(LocalColorScheme.provides(dark ? .dark : .light)) { Box(Modifier.fillMaxSize().testTag("window")) {
                NavigationSplitView(sidebar: {
                    List(style: .sidebar) { Section("Mail") {
                        ListRow(title: "Inbox", systemImage: "tray", selected: true) {}
                        ListRow(title: "Sent", systemImage: "paperplane") {}
                        ListRow(title: "Trash", systemImage: "trash") {}
                    } }
                }, detail: {
                    NavigationTitle("Letters"); ToolbarItems(trailing: { ToolbarButton(systemImage: "trash") {}; ToolbarButton("Edit") {} })
                    Box(Modifier.fillMaxSize().testTag("detail"), contentAlignment: .center) { Text("The detail") }
                })
                } }
            }) { t in
                try t.waitForIdle()
                try t.onNodeWithTag("window").captureToImage().pngData()?.write(to: URL(fileURLWithPath: "\(folder)/split-\(dark ? "dark" : "light").png"))
            }
        }
    }

    /// Pictures of menus like the ones of Tools/MacNative/LiveMenu.swift, with the pointer on the second item: MC_SHOTS=folder.
    func testMenuPictures() throws {
        // The pictures are written with MC_SHOTS=folder; where the menu opens is checked in any run.
        let folder = ProcessInfo.processInfo.environment["MC_SHOTS"]
        let none: () -> Void = {}
        let menus: [(String, [MenuItem])] = [
            ("plain", [MenuItem("Apple", action: none), MenuItem("Pear", action: none), MenuItem("Plum", isDisabled: true, action: none), .divider, MenuItem("Remove", action: none)]),
            ("checks", [MenuItem("Apple", isChecked: true, action: none), MenuItem("Pear", action: none), MenuItem("Plum", action: none)]),
            ("icons", [MenuItem("Share", systemImage: "square.and.arrow.up", action: none), MenuItem("Print", systemImage: "printer", action: none), .divider,
                       MenuItem("Trash", systemImage: "trash", action: none), MenuItem("Other", action: none)]),
            ("both", [MenuItem("Share", systemImage: "square.and.arrow.up", isChecked: true, action: none), MenuItem("Print", systemImage: "printer", action: none),
                      MenuItem("Trash", systemImage: "trash", action: none)])]
        for dark in [false, true] {
            for (name, items) in menus {
                try mac(CGSize(width: 220, height: 165), content: {
                    CompositionLocalProvider(LocalColorScheme.provides(dark ? .dark : .light)) {
                        Box(Modifier.fillMaxSize().testTag("window").background(dark ? Color(39 / 255, 39 / 255, 37 / 255) : Color(1, 1, 1))) {
                            MenuPopup(items: items, isPresented: Binding.constant(true), offset: CGPoint(x: 10, y: 7))
                        }
                    }
                }) { t in
                    try t.waitForIdle()
                    XCTAssertEqual(try t.onAllNodesWithText(items[0].title)[0].getBoundsInRoot().minX, 10, accuracy: 0.5, "where it was asked to open")
                    try XCTUnwrap(t.view).pointerDispatcher.hover(at: CGPoint(x: 40, y: 48), uptime: 10); try t.waitForIdle()
                    guard let folder else { return }
                    try t.onNodeWithTag("window").captureToImage().pngData()?.write(to: URL(fileURLWithPath: "\(folder)/menu-\(name)-\(dark ? "dark" : "light").png"))
                }
            }
        }
    }

    /// The iOS look is untouched by the Mac one: defaults keep their iOS sizes.
    func testOtherPlatformsKeepTheirLook() throws {
        try runComposeUiTest(size: CGSize(width: 400, height: 200)) { t in
            try t.setContent {
                CompositionLocalProvider(LocalControlLook.provides(.iOS)) {
                    Column { Button("Button", modifier: .testTag("b")) {}; Toggle("Label", isOn: Binding.constant(true), modifier: .testTag("t")) }
                }
            }
            XCTAssertGreaterThan(try t.onNodeWithTag("b").getBoundsInRoot().height, 28, "a Mac's is 24")
            XCTAssertEqual(try t.onNodeWithTag("t").getBoundsInRoot().width, 400, accuracy: 0.5)
        }
    }

    /// Right to left the slider's low end is at the right: a click near the left is near the top of the range.
    func testSliderRightToLeft() throws {
        let level = mutableStateOf(0.5)
        try mac(content: { CompositionLocalProvider(LocalLayoutDirection.provides(.rtl)) { Slider(value: level, modifier: .width(220).testTag("slider")) } }) { t in
            let view = try XCTUnwrap(t.view), s = try t.onNodeWithTag("slider").getBoundsInRoot()
            for down in [true, false] {
                view.pointerDispatcher.process([.init(id: PointerId(value: 950), position: CGPoint(x: s.minX + 50, y: s.midY), pressed: down, pressure: down ? 1 : 0, type: .mouse, altitude: nil, azimuth: nil)],
                                               uptime: down ? 9000 : 9080, platform: nil, buttons: PointerButtons(packedValue: down ? 1 : 0))
                try t.waitForIdle()
            }
            XCTAssertGreaterThan(level.value, 0.7)
        }
    }
}
