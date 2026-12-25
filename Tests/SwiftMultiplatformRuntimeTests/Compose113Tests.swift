import XCTest
@testable import SwiftMultiplatformRuntime

private final class Obj { var n: Int; init(_ n: Int) { self.n = n } }
private struct Inner { var title: String; var box: Obj }
private struct Item { var id: Int8; var inner: Inner; var tags: [Inner]; var onTap: (() -> Int)?; var note: Inner? }
private struct Generic<T> { var value: T; var flag: Bool }
private struct WeakHolder { weak var box: Obj?; var n: Int }
private struct UnownedHolder { unowned var box: Obj }
private struct Empty {}
private enum Event { case none, tapped(Obj), typed(String) }
private struct EventHolder { var event: Event }

/// What Compose 1.13.1 has and we lacked, and structs without `==` as parameters.
final class Compose113Tests: XCTestCase {
    private var recomposer: Recomposer!, comp: Composition!
    override func setUp() {
        let root = TNode("root")
        recomposer = Recomposer()
        comp = Composition(rootNode: root, applier: TApplier(root), recomposer: recomposer)
    }
    override func tearDown() { comp.dispose(); recomposer.cancel() }
    private func settle() { Snapshot.sendApplyNotifications(); recomposer.performRecompose() }

    private func tap(_ n: Int) -> () -> Int { { n } }
    private func item(_ box: Obj, title: String = String(repeating: "long ", count: 9), id: Int8 = 1, tap n: Int = 1, tags: [Inner] = [], note: Inner? = nil) -> Item {
        Item(id: id, inner: Inner(title: title, box: box), tags: tags, onTap: tap(n), note: note)
    }

    // MARK: Structs without ==

    func testTheSameFieldsAreTheSame() {
        let b = Obj(1), tags = [Inner(title: "t", box: b)]
        XCTAssertTrue(areEqual(item(b, tags: tags), item(b, tags: tags)))
        XCTAssertTrue(areEqual(item(b, note: Inner(title: String(repeating: "n", count: 40), box: b)), item(b, note: Inner(title: String(repeating: "n", count: 40), box: b))))
        XCTAssertTrue(areEqual(Generic(value: Inner(title: "a", box: b), flag: true), Generic(value: Inner(title: "a", box: b), flag: true)))
        XCTAssertTrue(areEqual(Empty(), Empty()))
        XCTAssertTrue(areEqual((1, "a", b), (1, "a", b)))
    }

    func testEveryOtherFieldIsSeen() {
        let b = Obj(1), c = Obj(1), tags = [Inner(title: "t", box: b)]
        XCTAssertFalse(areEqual(item(b), item(c)), "another object")
        XCTAssertFalse(areEqual(item(b), item(b, title: "x")))
        XCTAssertFalse(areEqual(item(b), item(b, id: 2)))
        XCTAssertFalse(areEqual(item(b), item(b, tap: 2)), "a closure that captured something else")
        XCTAssertFalse(areEqual(item(b, tags: tags), item(b)))
        XCTAssertFalse(areEqual(item(b, tags: tags), item(b, tags: [Inner(title: "t", box: b)])), "another array: compared like Kotlin's list, by instance")
        XCTAssertFalse(areEqual(item(b), item(b, note: Inner(title: "", box: b))))
        XCTAssertFalse(areEqual(Generic(value: b, flag: true), Generic(value: b, flag: false)))
        XCTAssertFalse(areEqual(Generic(value: 1, flag: true), Generic(value: "1", flag: true)), "another type")
        XCTAssertFalse(areEqual(WeakHolder(box: b, n: 1), WeakHolder(box: c, n: 1)))
        XCTAssertFalse(areEqual(WeakHolder(box: b, n: 1), WeakHolder(box: nil, n: 1)))
        XCTAssertFalse(areEqual(UnownedHolder(box: b), UnownedHolder(box: c)))
        XCTAssertFalse(areEqual((1, "a"), (1, "b")))
    }

    func testAnEnumWithoutEqualsNeverHidesAChange() {
        let b = Obj(1), c = Obj(1)
        XCTAssertFalse(areEqual(EventHolder(event: .tapped(b)), EventHolder(event: .tapped(c))))
        XCTAssertFalse(areEqual(EventHolder(event: .tapped(b)), EventHolder(event: .none)))
        XCTAssertFalse(areEqual(EventHolder(event: .typed("a")), EventHolder(event: .typed("b"))))
        XCTAssertFalse(areEqual(Event.typed("a"), Event.typed("b")))
    }

    func testAComposableSkipsForAStructWithoutEquals() {
        let tick = mutableStateOf(0), title = mutableStateOf("a"), b = Obj(1)
        var runs = 0
        comp.setContent {
            _ = tick.value
            Restartable(Inner(title: title.value, box: b)) { runs += 1 }
        }
        tick.value = 1; settle()
        XCTAssertEqual(runs, 1, "ran though the struct holds the same")
        title.value = "b"; settle()
        XCTAssertEqual(runs, 2)
    }

    func testAStructWithAChangedClosureRunsAgain() {
        let n = mutableStateOf(1), b = Obj(1)
        var seen: [Int] = []
        comp.setContent {
            let value = self.item(b, tap: n.value)
            Restartable(value) { seen.append(value.onTap!()) }
        }
        n.value = 2; settle()
        XCTAssertEqual(seen, [1, 2])
    }

    // MARK: SideEffect with keys

    func testSideEffectRunsForNewKeysOnly() {
        let tick = mutableStateOf(0), id = mutableStateOf("a")
        var seen: [String] = [], every = 0
        comp.setContent {
            _ = tick.value
            let i = id.value
            SideEffect(i, 1) { seen.append(i) }
            SideEffect { every += 1 }
        }
        XCTAssertEqual(seen, ["a"])
        tick.value = 1; settle()
        XCTAssertEqual(seen, ["a"]); XCTAssertEqual(every, 2)
        id.value = "b"; settle()
        XCTAssertEqual(seen, ["a", "b"])
        id.value = "a"; settle()
        XCTAssertEqual(seen, ["a", "b", "a"])
    }

    func testSideEffectRunsAfterDisposableEffect() {
        var order: [String] = []
        comp.setContent {
            SideEffect("k") { order.append("side") }
            DisposableEffect("k") { order.append("disposable"); return {} }
        }
        XCTAssertEqual(order, ["disposable", "side"])
    }

    // MARK: computedStateOf

    func testReadersRunOnlyWhenTheResultChanges() {
        let scroll = mutableStateOf(0), atTop = computedStateOf { scroll.value == 0 }
        var seen: [Bool] = []
        comp.setContent { Restartable("x") { seen.append(atTop.value) } }
        for v in [1, 2, 3, 0, 5] { scroll.value = v; settle() }
        XCTAssertEqual(seen, [true, false, true, false])
        XCTAssertEqual(atTop.value, false)
    }

    func testNothingIsCached() {
        var runs = 0
        let n = mutableStateOf(1), c = computedStateOf { runs += 1; return n.value * 2 }
        XCTAssertEqual(c.value, 2); XCTAssertEqual(c.value, 2)
        XCTAssertEqual(runs, 2)
        n.value = 4
        XCTAssertEqual(c.value, 8, "a read before the change was applied")
    }

    func testAValueThatWentThereAndBackIsNotKept() {
        let n = mutableStateOf(0), c = computedStateOf { n.value > 0 }, tick = mutableStateOf(0)
        var shown: Bool?
        comp.setContent { Restartable("x") { _ = tick.value; shown = c.value } }
        n.value = 1
        tick.value = 1
        Snapshot.observeReads({ _ in }) { XCTAssertTrue(c.value) }     // a reader saw the value in between
        n.value = 0
        settle()
        XCTAssertEqual(shown, false)
    }

    func testOtherStatesAreFollowedWhenTheCalculationTurnsToThem() {
        let useA = mutableStateOf(true), a = mutableStateOf(1), b = mutableStateOf(10), c = computedStateOf { useA.value ? a.value : b.value }
        var seen: [Int] = []
        comp.setContent { Restartable("x") { seen.append(c.value) } }
        b.value = 11; settle()
        useA.value = false; settle()
        b.value = 12; settle()
        a.value = 2; settle()
        XCTAssertEqual(seen, [1, 11, 12])
    }

    func testInsideADerivedStateAndAnotherComputedOne() {
        let n = mutableStateOf(0), even = computedStateOf { n.value % 2 == 0 }, both = computedStateOf { even.value && n.value > 2 }
        var runs = 0
        let text = derivedStateOf { runs += 1; return both.value ? "yes" : "no" }
        var seen: [String] = []
        comp.setContent { Restartable("x") { seen.append(text.value) } }
        for v in [1, 2, 3, 4, 6, 7] { n.value = v; settle() }
        XCTAssertEqual(seen, ["no", "yes", "no"])
        XCTAssertEqual(text.value, "no")
    }

    // MARK: Private changes in 1.13

    func testNotANumberIsNotAChange() {
        XCTAssertTrue(areEqual(Double.nan, Double.nan)); XCTAssertTrue(areEqual(Float.nan, Float.nan))
        XCTAssertFalse(areEqual(Double.nan, 1.0)); XCTAssertFalse(areEqual(Float(0), Float.nan))
    }

    func testALoopOverAListIsOneRead() {
        let list = mutableStateListOf(1, 2, 3)
        var reads = 0, seen: [Int] = []
        Snapshot.observeReads({ _ in reads += 1 }) { for n in list { seen.append(n); if n == 1 { list.append(9) } } }
        XCTAssertEqual(seen, [1, 2, 3]); XCTAssertEqual(reads, 1)
    }
}
