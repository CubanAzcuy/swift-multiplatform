// SPDX-License-Identifier: Apache-2.0
// What the Linux screen reader is told and what it can do, without AccessKit: real content through AccessibilityTreeBuilder.
#if os(Linux)
import XCTest
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
@testable import SwiftMultiplatform
import SwiftMultiplatformMaterial3

private typealias CGFloat = Double
private typealias CGSize = SwiftMultiplatformFoundation.CGSize
private typealias CGRect = SwiftMultiplatformFoundation.CGRect

@MainActor
private struct Read {
    let host: HeadlessHost
    let scale: Double
    func tree() -> (AccessibilityTreeBuilder, AccessibleTree) {
        let builder = AccessibilityTreeBuilder(scale: scale)
        return (builder, builder.build(title: "App", size: CGSize(width: 400 * scale, height: 400 * scale), windows: host.view.accessibilityWindows()))
    }
    /// The first node with this label or, for a text, this value.
    func node(_ name: String) -> AccessibleNode? { tree().1.nodes.first { $0.role != .textRun && ($0.label == name || $0.value == name) } }
    @discardableResult func ask(_ action: AccessibleAction, _ target: UInt64, text: String? = nil, number: Double? = nil,
                                selection: AccessibleSelection? = nil) -> Bool {
        let done = tree().0.perform(AccessibleRequest(action: action, target: target, text: text, number: number, selection: selection))
        host.settle()
        return done
    }
}

final class LinuxAccessibilityTests: XCTestCase {
    private func read(density: Double = 1, _ content: @escaping () -> Void, _ body: @MainActor (Read) -> Void) {
        MainActor.assumeIsolated {
            let h = HeadlessHost(width: 400, height: 400, density: density) { Box(Modifier.empty) { content() } }
            body(Read(host: h, scale: density))
            h.close()
        }
    }

    func testTheWindowHoldsWhatShows() {
        read({ Column { SwiftMultiplatformMaterial3.Text("One"); SwiftMultiplatformMaterial3.Text("Two") } }) { r in
            let tree = r.tree().1
            XCTAssertEqual(tree.focus, AccessibilityTreeBuilder.windowId)
            guard let window = tree.node(AccessibilityTreeBuilder.windowId) else { return XCTFail() }
            XCTAssertEqual(window.role, .window); XCTAssertEqual(window.label, "App")
            XCTAssertEqual(window.children.compactMap { tree.node($0)?.value }, ["One", "Two"])
            XCTAssertEqual(r.node("One")?.role, .label)
            XCTAssertNil(r.node("One")?.label, "AccessKit reads a label's name from its value")
        }
    }

    func testAButtonIsNamedByItsTextAndClicks() {
        var clicks = 0
        read(density: 2, { Box(Modifier.empty.size(100, 60).clickable { clicks += 1 }) { SwiftMultiplatformMaterial3.Text("Save") } }) { r in
            guard let button = r.node("Save") else { return XCTFail() }
            XCTAssertEqual(button.role, .button); XCTAssertTrue(button.actions.contains(.click)); XCTAssertEqual(button.children, [])
            XCTAssertEqual(button.bounds, CGRect(x: 0, y: 0, width: 200, height: 120), "pixels")
            XCTAssertTrue(r.ask(.click, button.id))
            XCTAssertEqual(clicks, 1)
        }
    }

    func testADisabledButtonTakesNoClick() {
        var clicks = 0
        read({ Box(Modifier.empty.size(100, 60).clickable(enabled: false) { clicks += 1 }) { SwiftMultiplatformMaterial3.Text("Save") } }) { r in
            guard let button = r.node("Save") else { return XCTFail() }
            XCTAssertTrue(button.isDisabled); XCTAssertFalse(button.actions.contains(.click))
            XCTAssertFalse(r.ask(.click, button.id))
            XCTAssertEqual(clicks, 0)
        }
    }

    func testAToggleSaysAndChangesItsState() {
        let on = mutableStateOf(false)
        read({ Box(Modifier.empty.size(100, 60).toggleable(value: on.value, role: .checkbox) { on.value = $0 }) { SwiftMultiplatformMaterial3.Text("Sync") } }) { r in
            guard let box = r.node("Sync") else { return XCTFail() }
            XCTAssertEqual(box.role, .checkBox); XCTAssertEqual(box.toggled, .off)
            XCTAssertTrue(r.ask(.click, box.id))
            XCTAssertEqual(r.node("Sync")?.toggled, .on)
        }
    }

    func testASliderHasItsRangeAndTakesAValue() {
        var value: Float = 2
        read({
            Box(Modifier.empty.size(100, 20).semantics { s in
                s.contentDescription = "Volume"; s.progressBarRangeInfo = ProgressBarRangeInfo(value, 0...10)
                s.setProgress { v in value = v; return true }
            }) {}
        }) { r in
            guard let slider = r.node("Volume") else { return XCTFail() }
            XCTAssertEqual(slider.role, .slider); XCTAssertEqual(slider.range, AccessibleRange(value: 2, min: 0, max: 10, step: 1))
            XCTAssertTrue(r.ask(.setValue, slider.id, number: 7))
            XCTAssertEqual(value, 7)
            r.ask(.setValue, slider.id, number: 99)
            XCTAssertEqual(value, 10, "kept inside the range")
        }
    }

    func testHeadingsDescriptionsAndWhatIsHidden() {
        read({
            Column {
                SwiftMultiplatformMaterial3.Text("Title", modifier: Modifier.empty.semantics { $0.heading() })
                Box(Modifier.empty.size(20, 20).semantics { $0.contentDescription = "Status"; $0.stateDescription = "Busy"; $0.liveRegion = .polite }) {}
                SwiftMultiplatformMaterial3.Text("Secret", modifier: Modifier.empty.semantics { $0.hideFromAccessibility() })
            }
        }) { r in
            XCTAssertEqual(r.node("Title")?.role, .heading); XCTAssertEqual(r.node("Title")?.level, 1)
            XCTAssertEqual(r.node("Status")?.description, "Busy"); XCTAssertEqual(r.node("Status")?.live, .polite)
            XCTAssertNil(r.node("Secret"))
        }
    }

    func testAFieldHasItsTextAsRunsAndTakesTextAndSelection() {
        let state = TextFieldState(initialText: "hello world")
        read({ BasicTextField(state: state, modifier: Modifier.empty.size(200, 40)) }) { r in
            let tree = r.tree().1
            guard let field = tree.nodes.first(where: { $0.role == .textInput }), let run = field.children.first.flatMap({ tree.node($0) }) else { return XCTFail() }
            XCTAssertEqual(run.role, .textRun); XCTAssertEqual(run.value, "hello world")
            XCTAssertEqual(run.characterLengths.count, 11); XCTAssertEqual(run.wordStarts, [6])
            XCTAssertEqual(field.selection?.focus, AccessiblePosition(run: run.id, index: 11))
            let word = AccessibleSelection(anchor: AccessiblePosition(run: run.id, index: 6), focus: AccessiblePosition(run: run.id, index: 11))
            XCTAssertTrue(r.ask(.setTextSelection, field.id, selection: word))
            XCTAssertEqual(state.selection, TextRange(6, 11))
            XCTAssertTrue(r.ask(.setValue, field.id, text: "bye"))
            XCTAssertEqual(state.text, "bye")
        }
    }

    func testAFocusedFieldIsTheTreesFocus() {
        let state = TextFieldState(initialText: "one")
        read({ BasicTextField(state: state, modifier: Modifier.empty.size(200, 40)) }) { r in
            guard let field = r.tree().1.nodes.first(where: { $0.role == .textInput }) else { return XCTFail() }
            XCTAssertTrue(r.ask(.focus, field.id))
            XCTAssertEqual(r.tree().1.focus, field.id)
        }
    }

    func testAPasswordIsNeverHandedOver() {
        read({ Box(Modifier.empty.size(200, 40).semantics { $0.editableText = "abc"; $0.password() }) {} }) { r in
            let tree = r.tree().1
            XCTAssertEqual(tree.nodes.first { $0.role == .passwordInput }?.children.count, 1)
            XCTAssertEqual(tree.nodes.first { $0.role == .textRun }?.value, "\u{2022}\u{2022}\u{2022}")
            XCTAssertFalse(tree.nodes.contains { $0.value == "abc" || $0.label == "abc" })
        }
    }

    func testScrollingToWhatIsOutOfSight() {
        let state = ScrollState()
        read({ Column(Modifier.empty.fillMaxSize().verticalScroll(state)) { self.rows() } }) { r in
            guard let row = r.node("Row 20") else { return XCTFail("rows that are scrolled out are still read") }
            XCTAssertTrue(row.actions.contains(.scrollIntoView))
            XCTAssertTrue(r.ask(.scrollIntoView, row.id))
            XCTAssertEqual(state.value, 21 * 50 - 400, accuracy: 1)
        }
    }
    private func rows() { for i in 0..<30 { SwiftMultiplatformMaterial3.Text("Row \(i)", modifier: Modifier.empty.size(400, 50)) } }

    func testALazyListSaysHowLongItIs() {
        read({
            LazyColumn(Modifier.empty.fillMaxSize()) { list in
                list.items(count: 100) { i in SwiftMultiplatformMaterial3.Text("Item \(i)", modifier: Modifier.empty.height(50)) }
            }
        }) { r in
            let tree = r.tree().1
            guard let list = tree.nodes.first(where: { $0.role == .list }) else { return XCTFail() }
            XCTAssertEqual(list.setSize, 100); XCTAssertTrue(list.actions.contains(.scrollDown))
            XCTAssertEqual(tree.nodes.first { $0.position == 2 }?.role, .listItem)
        }
    }

    func testBehindADialogNothingIsRead() {
        read({
            SwiftMultiplatformMaterial3.Text("Behind")
            AlertDialog(onDismissRequest: {}, confirmButton: { SwiftMultiplatformMaterial3.Text("OK") }, title: { SwiftMultiplatformMaterial3.Text("Sure?") })
        }) { r in
            XCTAssertNil(r.node("Behind"))
            XCTAssertNotNil(r.node("Sure?"))
        }
    }

    func testRunsSplitAtLinesAndAt255Characters() {
        let runs = AccessibleRun.split("ab\ncd\n")
        XCTAssertEqual(runs.map(\.text), ["ab\n", "cd\n", ""])
        XCTAssertEqual(AccessibleRun.split("").map(\.text), [""])
        XCTAssertEqual(AccessibleRun.split(String(repeating: "x", count: 300)).map(\.scalars.count), [255, 45])
    }

    func testOffsetsCountUtf16AndRunsCountCharacters() {
        // The emoji is two UTF-16 units, one character and four bytes.
        let runs = AccessibleRun.split("a😀\nb")
        XCTAssertEqual(runs[0].characterLengths, [1, 4, 1])
        XCTAssertTrue(AccessibleRun.position(utf16: 3, in: runs) == (run: 0, index: 2))
        XCTAssertTrue(AccessibleRun.position(utf16: 4, in: runs) == (run: 1, index: 0))
        XCTAssertTrue(AccessibleRun.position(utf16: 5, in: runs) == (run: 1, index: 1))
        XCTAssertEqual(AccessibleRun.utf16(run: 0, index: 2, in: runs), 3)
        XCTAssertEqual(AccessibleRun.utf16(run: 1, index: 1, in: runs), 5)
    }
}
#endif
