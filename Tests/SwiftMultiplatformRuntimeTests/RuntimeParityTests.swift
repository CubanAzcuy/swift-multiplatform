import Foundation
import XCTest
@testable import SwiftMultiplatformRuntime

struct Point2: Equatable { var x: Int; var y: Int }

func SavedPoint(_ registry: SaveableStateRegistry, _ out: (MutableState<Point2>) -> Void) {
    CompositionLocalProvider(LocalSaveableStateRegistry.provides(registry)) {
        let saver = listSaver(save: { (p: Point2) in [p.x, p.y] },
                              restore: { a in Point2(x: a[0] as! Int, y: a[1] as! Int) })
        let s = rememberSaveable(stateSaver: saver) { mutableStateOf(Point2(x: 0, y: 0)) }
        out(s)
        Leaf("\(s.value.x),\(s.value.y)")
    }
}

func HolderContent(_ holder: SaveableStateHolder, _ tab: Int, _ out: (MutableState<Int>) -> Void) {
    holder.SaveableStateProvider(tab) {
        let count = rememberSaveable { mutableStateOf(0) }
        out(count)
        Leaf("tab\(tab):\(count.value)")
    }
}

final class RuntimeParityTests: XCTestCase {
    private func make() -> (TNode, Composition, Recomposer) {
        let root = TNode("root")
        let recomposer = Recomposer()
        return (root, Composition(rootNode: root, applier: TApplier(root), recomposer: recomposer), recomposer)
    }

    private func settle(_ r: Recomposer) {
        Snapshot.sendApplyNotifications()
        r.performRecompose()
    }

    /// A number as a key is kept without a box: it finds what a boxed one left, and what it saves lies in the same place.
    func testANumberIsTheKeyItsBoxIs() {
        for i in [0, 1, -7, .max, .min] {
            let plain = ObjectKey.int(i), boxed = ObjectKey.other(AnyHashable(i))
            XCTAssertEqual(plain, boxed); XCTAssertEqual(boxed, plain)
            XCTAssertEqual(plain.stableHash, boxed.stableHash)
            XCTAssertEqual(Set([plain, boxed]).count, 1)
            XCTAssertNotEqual(plain, .int(i &+ 1)); XCTAssertNotEqual(plain, .other(AnyHashable("\(i)")))
        }
        XCTAssertEqual(ObjectKey.int(3), .other(AnyHashable(Int8(3))))
        XCTAssertEqual(Set([ObjectKey.int(3), .other(AnyHashable(Int8(3)))]).count, 1)

        // The same group, whichever way its key was given.
        let (_, comp, r) = make(), boxed = mutableStateOf(false)
        var made = 0
        comp.setContent {
            let content = { _ = remember { made += 1; return made } }
            if boxed.value { Self.keyAt(AnyHashable(5), content) } else { Self.keyAt(5, content) }
        }
        settle(r)
        boxed.value = true
        settle(r)
        XCTAssertEqual(made, 1)
    }
    private static func keyAt(_ id: Int, _ content: () -> Void) { key(id, file: "k", line: 1, column: 1, content: content) }
    private static func keyAt(_ id: AnyHashable, _ content: () -> Void) { key(id, file: "k", line: 1, column: 1, content: content) }

    func testReferentialPolicyTreatsEqualCopiesOfClassesAsChanges() {
        final class Box { let v: Int; init(_ v: Int) { self.v = v } }
        let (root, comp, r) = make()
        let state = mutableStateOf(Box(1), policy: referentialEqualityPolicy())
        var runs = 0
        comp.setContent { runs += 1; Leaf("\(state.value.v)") }
        state.value = Box(1)
        settle(r)
        XCTAssertEqual(runs, 2)
        XCTAssertEqual(root.texts, ["1"])
        comp.dispose()
    }

    func testStructuralPolicySkipsEqualWrites() {
        let (_, comp, r) = make()
        let state = mutableStateOf(Point2(x: 1, y: 1), policy: structuralEqualityPolicy())
        var runs = 0
        comp.setContent { runs += 1; _ = state.value }
        state.value = Point2(x: 1, y: 1)
        settle(r)
        XCTAssertEqual(runs, 1)
        comp.dispose()
    }

    func testSnapshotStateMapAndSetAreObservable() {
        let (root, comp, r) = make()
        let map = mutableStateMapOf(("a", 1))
        let set = mutableStateSetOf(1)
        comp.setContent { Leaf("\(map["a"] ?? 0)-\(set.count)") }
        map["a"] = 5
        set.insert(2)
        settle(r)
        XCTAssertEqual(root.texts, ["5-2"])
        comp.dispose()
    }

    func testStateListBulkOperations() {
        let list = mutableStateListOf(3, 1, 2)
        list.sort(by: <)
        XCTAssertEqual(list.values, [1, 2, 3])
        list.removeAll { $0 == 2 }
        list.addAll([4, 5])
        XCTAssertEqual(list.values, [1, 3, 4, 5])
    }

    func testMultiKeyKeyedGroups() {
        let (root, comp, r) = make()
        let items = mutableStateOf([(1, "a"), (2, "b")])
        comp.setContent {
            for (id, kind) in items.value { key(id, kind) { Leaf("\(id)\(kind)") } }
        }
        items.value = [(2, "b"), (1, "a")]
        settle(r)
        XCTAssertEqual(root.texts, ["2b", "1a"])
        comp.dispose()
    }

    func testSaverRoundTrip() {
        let registry = SaveableStateRegistry()
        var point: MutableState<Point2>!
        let r1 = TNode("r1")
        let first = Composition(rootNode: r1, applier: TApplier(r1), recomposer: nil)
        first.setContent { SavedPoint(registry) { point = $0 } }
        point.value = Point2(x: 3, y: 4)
        let saved = registry.performSave()
        first.dispose()
        XCTAssertTrue(saved.values.allSatisfy(canBeSaved))

        let r2 = TNode("r2")
        let second = Composition(rootNode: r2, applier: TApplier(r2), recomposer: nil)
        second.setContent { SavedPoint(SaveableStateRegistry(restored: saved)) { _ in } }
        XCTAssertEqual(r2.texts, ["3,4"])
        second.dispose()
    }

    func testPropertyListRegistryRoundTrip() {
        let registry = SaveableStateRegistry()
        var point: MutableState<Point2>!
        let r1 = TNode("r1")
        let first = Composition(rootNode: r1, applier: TApplier(r1), recomposer: nil)
        first.setContent { SavedPoint(registry) { point = $0 } }
        point.value = Point2(x: 7, y: 8)
        let plist = registry.performSavePropertyList()
        first.dispose()

        let r2 = TNode("r2")
        let second = Composition(rootNode: r2, applier: TApplier(r2), recomposer: nil)
        second.setContent { SavedPoint(SaveableStateRegistry(propertyList: plist)) { _ in } }
        XCTAssertEqual(r2.texts, ["7,8"])
        second.dispose()
    }

    func testSaveableStateHolderKeepsStatePerKey() {
        let (root, comp, r) = make()
        let tab = mutableStateOf(0)
        var counter: MutableState<Int>!
        comp.setContent {
            let holder = rememberSaveableStateHolder()
            HolderContent(holder, tab.value) { counter = $0 }
        }
        counter.value = 5
        settle(r)
        tab.value = 1                         // tab 0 leaves: its state is saved in the holder
        settle(r)
        XCTAssertEqual(root.texts, ["tab1:0"])
        tab.value = 0                         // back: restored
        settle(r)
        XCTAssertEqual(root.texts, ["tab0:5"])
        comp.dispose()
    }

    /// Composes `content` with a registry, saves it as a property list and composes it again from that.
    private func again(_ content: @escaping () -> Void, change: () -> Void) {
        // One place in the code: the keys are made of it.
        func show(_ r: SaveableStateRegistry) { CompositionLocalProvider(LocalSaveableStateRegistry.provides(r), content: content) }
        let registry = SaveableStateRegistry(), a = TNode("a"), first = Composition(rootNode: a, applier: TApplier(a), recomposer: nil)
        first.setContent { show(registry) }
        change()
        let plist = registry.performSavePropertyList()
        first.dispose()
        let data = try! PropertyListSerialization.data(fromPropertyList: plist, format: .binary, options: 0)
        let back = try! PropertyListSerialization.propertyList(from: data, format: nil) as! [String: Any]
        let restored = SaveableStateRegistry(propertyList: back)
        let b = TNode("b"), second = Composition(rootNode: b, applier: TApplier(b), recomposer: nil)
        second.setContent { show(restored) }
        second.dispose()
    }

    func testNilIsSavedAndASaverThatReturnsNilSavesNothing() {
        var state: MutableState<Int?>!, plain: [Int] = []
        again({
            state = rememberSaveable { mutableStateOf(5 as Int?) }
            plain.append(rememberSaveable(saver: Saver<Int, Int>(save: { _ in nil }, restore: { $0 })) { plain.count + 10 })
        }, change: { state.value = nil })
        XCTAssertNil(state.value)
        XCTAssertEqual(plain, [10, 11], "init ran again")
    }

    func testValuesOfOneKeyKeepTheirPlaces() {
        var seen: [Int] = []
        again({
            seen = []
            for i in 0..<3 { seen.append(rememberSaveable(saver: Saver<Int, Int>(save: { $0 == 1 ? nil : $0 }, restore: { $0 + 100 })) { i }) }
        }, change: {})
        XCTAssertEqual(seen, [100, 1, 102])
    }

    func testACodableValueIsSavedWithTheRest() {
        struct Film: Codable, Equatable { var title: String }
        var state: MutableState<Film>!, old: Film?
        again({
            state = rememberSerializable { mutableStateOf(Film(title: "a")) }
            old = rememberSaveableCodable { Film(title: state.value.title) }
        }, change: { state.value = Film(title: "b") })
        XCTAssertEqual(state.value.title, "b")
        XCTAssertEqual(old?.title, "a")
    }

    func testAHolderKeepsPagesWithNumbersAsKeys() {
        let tab = mutableStateOf(0); var counter: MutableState<Int>!, holder: SaveableStateHolder!
        again({ holder = rememberSaveableStateHolder(); HolderContent(holder, tab.value) { counter = $0 } }, change: { counter.value = 9 })
        XCTAssertEqual(counter.value, 9)
        XCTAssertTrue(holder.keys.contains(0))
    }

    func testRemovingTheStateOfAShownPageLeavesItAlone() {
        let (root, comp, r) = make(), tab = mutableStateOf(0), other = mutableStateOf(0)
        var counter: MutableState<Int>!, holder: SaveableStateHolder!
        comp.setContent { _ = other.value; holder = rememberSaveableStateHolder(); HolderContent(holder, tab.value) { counter = $0 } }
        counter.value = 5; settle(r)
        holder.removeState(0); other.value = 1; settle(r)
        XCTAssertEqual(root.texts, ["tab0:5"])
        tab.value = 1; settle(r); tab.value = 0; settle(r)
        XCTAssertEqual(root.texts, ["tab0:0"], "not kept when it left")
        comp.dispose()
    }

    func testASaverAndInputsOfNow() {
        let (_, comp, r) = make(), factor = mutableStateOf(1), input = mutableStateOf(0), registry = SaveableStateRegistry()
        var made = 0
        comp.setContent {
            CompositionLocalProvider(LocalSaveableStateRegistry.provides(registry)) {
                Restartable("r") { let f = factor.value; _ = rememberSaveable(input.value, saver: Saver<Int, Int>(save: { $0 * f }, restore: { $0 })) { made += 1; return made } }
            }
        }
        factor.value = 10; settle(r)
        XCTAssertEqual(registry.performSave().values.first as? Int, 10)
        input.value = 1; settle(r)
        XCTAssertEqual(registry.performSave().values.first as? Int, 20)
        comp.dispose()
    }

    func testWritesThatChangeNothingTellNobody() {
        final class Thing {}
        let nan = mutableStateOf(Double.nan), thing = Thing(), object = mutableStateOf(thing), list = SnapshotStateList([1, 2])
        Snapshot.sendApplyNotifications()
        var told = 0
        let h = Snapshot.registerApplyObserver { _ in told += 1 }
        nan.value = .nan; object.value = thing
        list[0] = 1; list.removeAll { $0 > 5 }; list.append(contentsOf: []); list.sort { $0 < $1 }
        Snapshot.sendApplyNotifications()
        XCTAssertEqual(told, 0)
        object.value = Thing(); list[0] = 3
        Snapshot.sendApplyNotifications()
        XCTAssertEqual(told, 1)
        h.dispose()
    }

    func testObserversAreToldInTheOrderTheyCame() {
        let s = mutableStateOf(0); var order: [Int] = []
        let all = (0..<12).map { i in Snapshot.registerApplyObserver { _ in order.append(i) } }
        s.value = 1; Snapshot.sendApplyNotifications()
        XCTAssertEqual(order, Array(0..<12))
        for h in all { h.dispose() }
    }

    func testANestedSnapshotOutlivesItsParent() {
        let s = mutableStateOf(0), parent = Snapshot.takeMutableSnapshot()
        parent.enter { s.value = 1 }
        let nested = parent.takeNestedMutableSnapshot()
        parent.dispose()
        XCTAssertEqual(nested.enter { s.value }, 1)
        nested.dispose()
        XCTAssertEqual(s.value, 0)
    }

    func testSiteKeysHashFileContentsNotAddresses() {
        // Two different StaticStrings with equal contents give the same key, so keys are launch-stable.
        let a: StaticString = "Feature/Screen.swift"
        let b: StaticString = "Feature/Screen.swift"
        XCTAssertEqual(siteKey(a, 10, 4), siteKey(b, 10, 4))
        XCTAssertNotEqual(siteKey(a, 10, 4), siteKey(a, 11, 4))
        XCTAssertEqual(siteKey(a, 10, 4), 4927919661020108385)      // a number from another launch: an address could not give it again
    }

    func testRememberUpdatedStateIsObservableState() {
        let (_, comp, _) = make()
        var ref: UpdatedRef<Int>!
        comp.setContent { ref = rememberUpdatedState(1) }
        var reads = 0
        _ = Snapshot.observeReads({ _ in reads += 1 }) { ref.value }
        XCTAssertEqual(reads, 1)
        comp.dispose()
    }

    func testLifecycleRegistryOwnerIsCappedByParent() {
        let parent = Lifecycle(initial: .resumed)
        let child = LifecycleRegistryOwner(parent: parent)
        XCTAssertEqual(child.lifecycle.currentStateUntracked, .resumed)
        child.maxState = .started
        XCTAssertEqual(child.lifecycle.currentStateUntracked, .started)
        parent.moveTo(.created)
        XCTAssertEqual(child.lifecycle.currentStateUntracked, .created)
        child.destroy()
        XCTAssertEqual(child.lifecycle.currentStateUntracked, .destroyed)
    }

    @MainActor
    func testSnapshotFlowEmitsDistinctValues() async {
        let state = mutableStateOf(1)
        var received: [Int] = []
        let stream = snapshotFlow { state.value / 10 }
        let task = Task { @MainActor in
            for await v in stream {
                received.append(v)
                if received.count == 2 { break }
            }
        }
        while received.isEmpty { await Task.yield() }     // cold: the block runs once it is collected
        state.value = 2                        // another value, the same result: no emission
        Snapshot.sendApplyNotifications()
        for _ in 0..<50 { await Task.yield() }
        state.value = 20
        Snapshot.sendApplyNotifications()
        _ = await task.value
        XCTAssertEqual(received, [0, 2])
    }

    @MainActor
    func testProduceStateDeliversValues() async {
        let (root, comp, r) = make()
        comp.setContent {
            let v = produceState(initial: "loading") { scope in scope.value = "done" }
            Leaf(v)
        }
        XCTAssertEqual(root.texts, ["loading"])
        for _ in 0..<5 { await Task.yield() }
        settle(r)
        XCTAssertEqual(root.texts, ["done"])
        comp.dispose()
    }

    @MainActor
    func testCoroutineScopeTasksAreCancelledOnLeave() async {
        let (_, comp, r) = make()
        let show = mutableStateOf(true)
        var scope: TaskScope?
        comp.setContent { if show.value { scope = rememberCoroutineScope() } }
        let task = scope!.launch { try? await Task.sleep(nanoseconds: 5_000_000_000) }
        show.value = false
        settle(r)
        XCTAssertTrue(task.isCancelled)
        comp.dispose()
    }
}
