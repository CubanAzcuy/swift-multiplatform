import XCTest
@testable import SwiftMultiplatformRuntime

private final class Kept { var values: [String: MutableState<Int>] = [:] }

@Composable
private func Card(_ name: String, _ kept: Kept) {
    kept.values[name] = rememberSaveable { mutableStateOf(0) }
}
@Composable
private func Maybe(_ show: MutableState<Bool>, _ kept: Kept) {
    if show.value { Card("A", kept) }
    Card("B", kept)
}
@Composable
private func Branches(_ first: MutableState<Bool>, _ kept: Kept) {
    if first.value { Card("one", kept) } else { Card("two", kept) }
}
/// No `key`; what a row remembers is made only in rows that are open.
@Composable
private func Rows(_ open: MutableState<[Bool]>, _ kept: Kept) {
    for (i, isOpen) in open.value.enumerated() {
        if !isOpen { continue }
        kept.values["row \(i)"] = rememberSaveable { mutableStateOf(0) }
        Card("card \(i)", kept)
    }
}
@Composable
private func KeyedRows(_ ids: MutableState<[Int]>, _ kept: Kept) {
    for id in ids.value { key(id) { Card("\(id)", kept) } }
}
@Composable
private func Grid(_ kept: Kept) {
    for row in 0..<3 { for column in 0..<3 { Card("\(row),\(column)", kept) } }
}

/// Google's `testTwoStates_withExtraFunction_firstStateIsConditional`, with the macro's own salt inside the `if`.
@Composable
private func Conditional(_ needFirst: MutableState<Bool>, _ kept: Kept) {
    if needFirst.value { Card("first", kept) }
    Card("second", kept)
}

/// What a value belongs to: its place in the code and the turn of the loop, as the groups of Kotlin's compiler make it.
final class CallSiteTests: SaveableCompositionTestCase {
    func testAnIfThatTurnsOnTakesNothingFromTheCallAfterIt() {
        let show = mutableStateOf(false), kept = Kept()
        setRestorableContent { Maybe(show, kept) }
        let b = kept.values["B"]!
        b.value = 7
        show.value = true; advance()
        XCTAssertEqual(kept.values["A"]?.value, 0)
        XCTAssertTrue(kept.values["B"] === b)
        show.value = false; advance()
        XCTAssertTrue(kept.values["B"] === b)
    }

    func testAConditionalCallBeforeAStateRestores() {
        let needFirst = mutableStateOf(true), kept = Kept()
        setRestorableContent { Conditional(needFirst, kept) }
        kept.values["second"]!.value = 7
        advance()
        needFirst.value = false
        emulateSavedInstanceStateRestore()
        XCTAssertEqual(kept.values["second"]?.value, 7)
    }

    func testTheBranchesOfAnIfShareNothing() {
        let first = mutableStateOf(true), kept = Kept()
        setRestorableContent { Branches(first, kept) }
        kept.values["one"]!.value = 7
        first.value = false; advance()
        XCTAssertEqual(kept.values["two"]?.value, 0)
    }

    /// A list or a `SubcomposeLayout` inside a loop composes its content on its own: its keys may not hang on the turn it starts in.
    func testACompositionStartedInALoopHasTheSameKeysInEveryTurn() {
        var keys: [Int] = [], count = 0
        for _ in 0..<3 {
            let saved = CallSite.enterTurn(&count), turn = ComposeThreadState.current.turns.all
            let root = TNode("root"), composition = Composition(rootNode: root, applier: TApplier(root), recomposer: Recomposer())
            composition.setContent { keys.append(siteKey("file", 1, 1)) }
            XCTAssertEqual(ComposeThreadState.current.turns.all, turn, "and the loop goes on where it was")
            composition.dispose()
            CallSite.leaveTurn(saved)
        }
        XCTAssertEqual(Set(keys).count, 1)
    }

    func testRowsWithoutAKeyKeepTheirOwnValues() {
        let open = mutableStateOf([true, true, true]), kept = Kept()
        setRestorableContent { Rows(open, kept) }
        for i in 0..<3 { kept.values["row \(i)"]!.value = i + 1; kept.values["card \(i)"]!.value = i + 10 }
        let last = kept.values["row 2"]!
        open.value = [false, true, true]; advance()
        XCTAssertTrue(kept.values["row 2"] === last)
        XCTAssertEqual(kept.values["card 1"]?.value, 11)
    }

    func testSavedValuesOfRowsWithoutAKeyGoToTheirRow() {
        let open = mutableStateOf([true, true, true]), kept = Kept()
        setRestorableContent { Rows(open, kept) }
        for i in 0..<3 { kept.values["row \(i)"]!.value = i + 1; kept.values["card \(i)"]!.value = i + 10 }
        open.value = [false, true, true]        // the first row is closed when the app comes back
        kept.values = [:]
        emulateSavedInstanceStateRestore()
        XCTAssertNil(kept.values["row 0"])
        XCTAssertEqual(kept.values["row 1"]?.value, 2); XCTAssertEqual(kept.values["row 2"]?.value, 3)
        XCTAssertEqual(kept.values["card 1"]?.value, 11); XCTAssertEqual(kept.values["card 2"]?.value, 12)
    }

    func testKeyedRowsMove() {
        let ids = mutableStateOf([1, 2, 3]), kept = Kept()
        setRestorableContent { KeyedRows(ids, kept) }
        let before = kept.values
        ids.value = [3, 1, 2]; advance()
        for id in ["1", "2", "3"] { XCTAssertTrue(kept.values[id] === before[id], id) }
        ids.value = [2]; advance()
        XCTAssertTrue(kept.values["2"] === before["2"])
    }

    func testLoopsInLoops() {
        let kept = Kept()
        setRestorableContent { Grid(kept) }
        for (n, k) in kept.values.keys.sorted().enumerated() { kept.values[k]!.value = n + 1 }
        kept.values = [:]
        emulateSavedInstanceStateRestore()
        XCTAssertEqual(kept.values.keys.sorted().map { kept.values[$0]!.value }, Array(1...9))
    }
}
