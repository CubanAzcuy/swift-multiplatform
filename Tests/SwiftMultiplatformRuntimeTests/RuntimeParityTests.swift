import XCTest
@testable import SwiftMultiplatformRuntime

struct Point2: Equatable { var x: Int; var y: Int }

func SavedPoint(_ registry: SaveableStateRegistry, _ out: (MutableState<Point2>) -> Void) {
    CompositionLocalProvider(LocalSaveableStateRegistry.provides(registry)) {
        let saver = listSaver(save: { (p: Point2) in [p.x, p.y] },
                              restore: { a in Point2(x: a[0] as! Int, y: a[1] as! Int) })
        let s = rememberSaveable(saver: saver) { Point2(x: 0, y: 0) }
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

    func testSiteKeysHashFileContentsNotAddresses() {
        // Two different StaticStrings with equal contents give the same key, so keys are launch-stable.
        let a: StaticString = "Feature/Screen.swift"
        let b: StaticString = "Feature/Screen.swift"
        XCTAssertEqual(siteKey(a, 10, 4), siteKey(b, 10, 4))
        XCTAssertNotEqual(siteKey(a, 10, 4), siteKey(a, 11, 4))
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
        let stream = snapshotFlow { state.value * 10 }
        let task = Task { @MainActor in
            for await v in stream {
                received.append(v)
                if received.count == 2 { break }
            }
        }
        await Task.yield()
        state.value = 1                        // equal: no emission
        state.value = 2
        Snapshot.sendApplyNotifications()
        _ = await task.value
        XCTAssertEqual(received, [10, 20])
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
