import XCTest
@testable import SwiftMultiplatformRuntime

// MARK: - Helpers

func Container(_ name: String, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
               content: () -> Void) {
    let c = Composer.current!
    _ = c.startNode(siteKey(file, line, column)) { TNode(name) }
    content()
    c.endNode()
}

/// What `@Composable func Card(title: String, content: @escaping () -> Void)` expands to.
func Card(_ title: String, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
          content: @escaping () -> Void) {
    let c = Composer.current!
    let key = siteKey(file, line, column)
    let box = c.rememberLambda(key &+ 1, content)
    restartable(key, [title, box.token]) {
        Leaf(title)
        invokeComposableLambda(key &+ 1000, box)
    }
}

var clickerRuns = 0
var clickerAction: (() -> Void)?
/// An event callback param: never invoked during composition, so the callee keeps skipping.
func Clicker(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, onClick: @escaping () -> Void) {
    let c = Composer.current!
    let key = siteKey(file, line, column)
    let box = c.rememberLambda(key &+ 1, onClick)
    restartable(key, [box.token]) { clickerRuns += 1; clickerAction = { box.fn() }; Leaf("button") }
}

final class V7RuntimeTests: XCTestCase {
    var root: TNode!
    var recomposer: Recomposer!
    var comp: Composition!

    override func setUp() {
        root = TNode("root")
        recomposer = Recomposer()
        comp = Composition(rootNode: root, applier: TApplier(root), recomposer: recomposer)
        Counter.remembered = 0
        Counter.forgotten = 0
    }
    override func tearDown() { comp.dispose(); recomposer.cancel() }

    private func settle() {
        Snapshot.sendApplyNotifications()
        recomposer.performRecompose()
    }

    // MARK: Writes from elsewhere while a pass is composing

    #if !os(WASI)   // wasm: writes from a second thread and waits for it
    /// Writes on another thread, in the global snapshot, and waits for it.
    private func elsewhere(_ write: @escaping () -> Void) {
        let done = DispatchSemaphore(value: 0)
        Thread.detachNewThread { write(); done.signal() }
        done.wait()
    }

    func testWriteDuringTheFirstCompositionIsShown() {
        let s = mutableStateOf(0)
        var seen: [Int] = []
        comp.setContent { restartable(1, []) { seen.append(s.value); if seen.count == 1 { self.elsewhere { s.value = 1 } } } }
        settle()
        XCTAssertEqual(seen, [0, 1])
        settle()
        XCTAssertEqual(seen, [0, 1], "one more pass, not one each frame")
    }
    #endif

    func testWriteBetweenComposingAheadAndApplyingIsShown() {
        let s = mutableStateOf(0)
        var seen: [Int] = []
        let p = comp.precompose({ restartable(1, []) { seen.append(s.value) } }, reuse: false)
        s.value = 1
        Snapshot.sendApplyNotifications()       // before the pass has any readers
        p.apply()
        settle()
        XCTAssertEqual(seen, [0, 1])
    }

    func testWriteDuringAPausedCompositionIsShown() {
        let s = mutableStateOf(0)
        var seen: [Int] = []
        let p = comp.setPausableContent { restartable(1, []) { seen.append(s.value) } }
        p.resume { false }
        s.value = 1
        Snapshot.sendApplyNotifications()
        p.apply()
        settle()
        XCTAssertEqual(seen, [0, 1])
    }

    // MARK: MVCC snapshots

    func testMutableSnapshotIsIsolatedUntilApplied() {
        let s = mutableStateOf(1)
        let snap = Snapshot.takeMutableSnapshot()
        snap.enter {
            s.value = 2
            XCTAssertEqual(s.value, 2)
        }
        XCTAssertEqual(s.value, 1)
        XCTAssertTrue(snap.apply().succeeded)
        snap.dispose()
        XCTAssertEqual(s.value, 2)
    }

    func testConcurrentDifferentWritesConflict() {
        let s = mutableStateOf(0)
        let a = Snapshot.takeMutableSnapshot(), b = Snapshot.takeMutableSnapshot()
        a.enter { s.value = 1 }
        b.enter { s.value = 2 }
        XCTAssertTrue(a.apply().succeeded)
        XCTAssertFalse(b.apply().succeeded)
        a.dispose(); b.dispose()
        XCTAssertEqual(s.value, 1)
    }

    func testConcurrentEqualWritesMerge() {
        let s = mutableStateOf(0)
        let a = Snapshot.takeMutableSnapshot(), b = Snapshot.takeMutableSnapshot()
        a.enter { s.value = 5 }
        b.enter { s.value = 5 }
        XCTAssertTrue(a.apply().succeeded)
        XCTAssertTrue(b.apply().succeeded)
        a.dispose(); b.dispose()
        XCTAssertEqual(s.value, 5)
    }

    func testCustomMergePolicy() {
        let counter = mutableStateOf(10, policy: SnapshotMutationPolicy(equivalent: { $0 == $1 },
                                                                        merge: { prev, cur, applied in cur + applied - prev }))
        let a = Snapshot.takeMutableSnapshot(), b = Snapshot.takeMutableSnapshot()
        a.enter { counter.value += 1 }
        b.enter { counter.value += 5 }
        XCTAssertTrue(a.apply().succeeded)
        XCTAssertTrue(b.apply().succeeded)
        a.dispose(); b.dispose()
        XCTAssertEqual(counter.value, 16)
    }

    func testNestedSnapshotAppliesToParentOnly() {
        let s = mutableStateOf("a")
        let parent = Snapshot.takeMutableSnapshot()
        let child = parent.takeNestedMutableSnapshot()
        child.enter { s.value = "b" }
        parent.enter { XCTAssertEqual(s.value, "a") }
        XCTAssertTrue(child.apply().succeeded)
        child.dispose()
        parent.enter { XCTAssertEqual(s.value, "b") }
        XCTAssertEqual(s.value, "a")
        XCTAssertTrue(parent.apply().succeeded)
        parent.dispose()
        XCTAssertEqual(s.value, "b")
    }

    func testReadOnlySnapshotIsFrozen() {
        let s = mutableStateOf(1)
        let snap = Snapshot.takeSnapshot()
        s.value = 2
        snap.enter { XCTAssertEqual(s.value, 1) }
        snap.dispose()
        XCTAssertEqual(s.value, 2)
    }

    func testWithMutableSnapshotThrowsOnConflict() {
        let s = mutableStateOf(0)
        XCTAssertThrowsError(try Snapshot.withMutableSnapshot {
            s.value = 1
            Snapshot.global { s.value = 2 }        // concurrent write outside the snapshot
        })
        XCTAssertEqual(s.value, 2)
        XCTAssertNoThrow(try Snapshot.withMutableSnapshot { s.value = 3 })
        XCTAssertEqual(s.value, 3)
    }

    func testDerivedStateSeesSnapshotValues() {
        let s = mutableStateOf(1)
        let doubled = derivedStateOf { s.value * 2 }
        XCTAssertEqual(doubled.value, 2)
        let snap = Snapshot.takeMutableSnapshot()
        snap.enter {
            s.value = 3
            XCTAssertEqual(doubled.value, 6)
        }
        XCTAssertEqual(doubled.value, 2)
        snap.dispose()
    }

    func testStateListIsSnapshotIsolated() {
        let list = mutableStateListOf(1, 2)
        let snap = Snapshot.takeMutableSnapshot()
        snap.enter { list.append(3) }
        XCTAssertEqual(list.values, [1, 2])
        XCTAssertTrue(snap.apply().succeeded)
        snap.dispose()
        XCTAssertEqual(list.values, [1, 2, 3])
    }

    #if !os(WASI)   // wasm: writes from a second thread and waits for it
    func testBackgroundThreadWritesAreSafeAndApplied() {
        let s = mutableStateOf(0)
        let t = mutableStateOf(0), done = DispatchGroup()
        DispatchQueue.global().async(group: done) { for i in 1...1000 { s.value = i } }
        DispatchQueue.global().async(group: done) { for i in 1...1000 { t.value = i } }
        var last = 0
        // Read and sent while both write.
        while done.wait(timeout: .now()) == .timedOut {
            Snapshot.sendApplyNotifications()
            let now = s.value
            XCTAssertGreaterThanOrEqual(now, last)
            last = now
        }
        Snapshot.sendApplyNotifications()
        XCTAssertEqual(s.value, 1000)
        XCTAssertEqual(t.value, 1000)
    }
    #endif

    func testAbandonedCompositionDiscardsItsStateWrites() {
        let s = mutableStateOf(0)
        comp.setContent { Leaf("\(s.untrackedValue)") }
        let p = comp.precompose({ s.value = 9; Leaf("x") }, reuse: false)
        p.abandon()
        XCTAssertEqual(s.value, 0)
        comp.setContent { s.value = 7; Leaf("y") }
        XCTAssertEqual(s.value, 7)
    }

    // MARK: CompositionLocals

    func testDynamicLocalRecomposesOnlyReaders() {
        let local = compositionLocalOf { 0 }
        let v = mutableStateOf(1)
        var readerRuns = 0, otherRuns = 0
        comp.setContent {
            CompositionLocalProvider(local.provides(v.value)) {
                Restartable("other") { otherRuns += 1; Leaf("x") }
                Restartable("reader") { readerRuns += 1; Leaf("\(local.current)") }
            }
        }
        v.value = 2
        settle()
        XCTAssertEqual(root.texts, ["x", "2"])
        XCTAssertEqual(otherRuns, 1)
        XCTAssertEqual(readerRuns, 2)
    }

    /// Compose treats an invalidation of a scope that is composing (and reads the value later in the same
    /// pass) as imminent: providing a fresh unequal value read inline by the providing scope must not
    /// schedule that scope again, or it recomposes forever.
    /// Reads inside a SideEffect happen after the pass, outside composition: they must not subscribe the
    /// scope (NavigationTitle's `if page.title != title { page.title = title }` re-ran every page once).
    func testSideEffectReadsDoNotSubscribeTheScope() {
        let s = mutableStateOf("a")
        var runs = 0
        comp.setContent {
            Restartable("page") {
                runs += 1
                SideEffect { if s.value != "b" { s.value = "b" } }
                Leaf("p")
            }
        }
        settle(); settle(); settle()
        XCTAssertEqual(runs, 1, "a SideEffect's own read+write must not recompose its scope")
        s.value = "c"
        settle(); settle()
        XCTAssertEqual(runs, 1, "the scope never read the state during composition")
    }

    func testUnstableDynamicLocalReadInProvidingScopeDoesNotLoop() {
        final class Box {}
        let local = compositionLocalOf { Box() }
        let trigger = mutableStateOf(0)
        var runs = 0
        var skippedReaderRuns = 0
        comp.setContent {
            runs += 1
            _ = trigger.value
            CompositionLocalProvider(local.provides(Box())) {
                Leaf("\(ObjectIdentifier(local.current).hashValue != 0)")
                Restartable("skipped") { skippedReaderRuns += 1; _ = local.current; Leaf("r") }
            }
        }
        settle(); settle(); settle()
        XCTAssertEqual(runs, 1, "the providing scope must settle after its first pass")
        trigger.value = 1
        settle(); settle(); settle()
        XCTAssertEqual(runs, 2)
        XCTAssertEqual(skippedReaderRuns, 2, "a reader that skipped still gets the new value")
    }

    /// Negative control: a scope that read a state *before* the pass wrote it saw the old value and must
    /// still recompose.
    func testScopeThatReadBeforeACompositionWriteStillRecomposes() {
        let s = mutableStateOf(0)
        let go = mutableStateOf(false)
        var seen: [Int] = []
        comp.setContent {
            Restartable("reader") { seen.append(s.value); Leaf("\(s.value)") }
            Restartable("writer") { if go.value && s.untrackedValue == 0 { s.value = 5 }; Leaf("w") }
        }
        go.value = true
        settle(); settle()
        XCTAssertEqual(seen.last, 5, "the earlier reader recomposes with the value written later in the pass")
        XCTAssertEqual(root.texts.first, "5")
    }

    func testStaticLocalRecomposesTheSubtree() {
        let local = staticCompositionLocalOf { 0 }
        let v = mutableStateOf(1)
        var otherRuns = 0
        comp.setContent {
            CompositionLocalProvider(local.provides(v.value)) {
                Restartable("other") { otherRuns += 1; Leaf("x") }
                Restartable("reader") { Leaf("\(local.current)") }
            }
        }
        v.value = 2
        settle()
        XCTAssertEqual(root.texts, ["x", "2"])
        XCTAssertEqual(otherRuns, 2)
    }

    func testProvidesDefaultAndComputed() {
        let base = compositionLocalOf { 1 }
        let derived = compositionLocalOf { 0 }
        let computedDefault = compositionLocalWithComputedDefaultOf { $0.currentValue(base) * 100 }
        comp.setContent {
            CompositionLocalProvider(base.provides(2)) {
                CompositionLocalProvider(base.providesDefault(9), derived.providesComputed { $0.currentValue(base) * 10 }) {
                    Leaf("\(base.current) \(derived.current) \(computedDefault.current)")
                }
            }
        }
        XCTAssertEqual(root.texts, ["2 20 200"])
    }

    func testCompositionLocalContextCarriesLocals() {
        let local = compositionLocalOf { "default" }
        var captured: CompositionLocalContext!
        comp.setContent {
            CompositionLocalProvider(local.provides("provided")) { captured = currentCompositionLocalContext }
        }
        let other = TNode("other")
        let second = Composition(rootNode: other, applier: TApplier(other), recomposer: recomposer)
        second.setContent { CompositionLocalProvider(captured) { Leaf(local.current) } }
        XCTAssertEqual(other.texts, ["provided"])
        second.dispose()
    }

    // MARK: Movable content

    func testMovableContentKeepsStateAcrossParents() {
        let inA = mutableStateOf(true)
        var ids: [ObjectIdentifier] = []
        comp.setContent {
            let mc = remember { movableContentOf {
                let counter = remember { Counter(7) }
                ids.append(ObjectIdentifier(counter))
                Leaf("m")
            } }
            Container("A") { if inA.value { mc() } }
            Container("B") { if !inA.value { mc() } }
        }
        for step in 0..<4 {
            inA.value.toggle()
            settle()
            let a = root.children[0], b = root.children[1]
            XCTAssertEqual(a.texts, inA.value ? ["m"] : [], "step \(step)")
            XCTAssertEqual(b.texts, inA.value ? [] : ["m"], "step \(step)")
            XCTAssertEqual(Set(ids).count, 1, "step \(step)")
            XCTAssertEqual(Counter.remembered, 1, "state moved, not recreated (step \(step))")
            XCTAssertEqual(Counter.forgotten, 0)
        }
        comp.slotTable.validate()
    }

    func testMovableContentDroppedIsForgotten() {
        let show = mutableStateOf(true)
        comp.setContent {
            let mc = remember { movableContentOf { _ = remember { Counter(1) }; Leaf("m") } }
            if show.value { mc() }
        }
        show.value = false
        settle()
        XCTAssertEqual(Counter.forgotten, 1)
        XCTAssertEqual(root.texts, [])
    }

    // MARK: ReusableContent

    func testReusableContentReusesNodesAndResetsState() {
        let id = mutableStateOf(1)
        comp.setContent {
            ReusableContent(id.value) {
                _ = remember { Counter(id.value) }
                Leaf("item \(id.value)")
            }
        }
        let node = root.children[0]
        id.value = 2
        settle()
        XCTAssertTrue(root.children[0] === node, "node reused")
        XCTAssertEqual(root.texts, ["item 2"])
        XCTAssertEqual(Counter.remembered, 2)
        XCTAssertEqual(Counter.forgotten, 1)
        comp.slotTable.validate()
    }

    // MARK: Lambdas (strong skipping)

    func testContentLambdaWithNewCapturesRecomposesTheCallee() {
        let name = mutableStateOf("a")
        comp.setContent {
            let captured = name.value                 // read in the caller, captured by the lambda
            Card("title") { Leaf("hello \(captured)") }
        }
        XCTAssertEqual(root.texts, ["title", "hello a"])
        name.value = "b"
        settle()
        XCTAssertEqual(root.texts, ["title", "hello b"], "content must not be stale")
    }

    func testEventCallbackKeepsCalleeSkippable() {
        let tick = mutableStateOf(0)
        clickerRuns = 0
        var clicks = 0
        comp.setContent {
            let t = tick.value
            Leaf("\(t)")
            Clicker { clicks += t }
        }
        tick.value = 1
        settle()
        XCTAssertEqual(clickerRuns, 1, "callee skipped")
        clickerAction?()
        XCTAssertEqual(clicks, 1, "the skipped callee calls the newest closure")
        clickerAction = nil
    }

    // MARK: Reports and tracing

    func testCompilerReportClassifiesParameters() {
        ComposeCompilerReports.reset()
        ComposeCompilerReports.isEnabled = true
        defer { ComposeCompilerReports.isEnabled = false }
        struct Unstable { var x: Int }
        comp.setContent {
            ComposeCompilerReports.register(42, "Row", "Test.swift:1", kind: .restartable, params: ["title", "u", "model"])
            restartable(42, ["t", Unstable(x: 1), Counter(1)]) { Leaf("r") }
        }
        let report = ComposeCompilerReports.report()
        XCTAssertTrue(report.contains("restartable skippable fun Row(stable title, unstable u, identity model)"), report)
        XCTAssertEqual(ComposeCompilerReports.metrics()["unstableParams"], 1)
    }

    func testRecompositionCounterTracer() {
        let counter = RecompositionCounter()
        Composer.tracer = counter
        defer { Composer.tracer = nil }
        let s = mutableStateOf(0)
        comp.setContent { Restartable("x") { Leaf("\(s.value)") } }
        s.value = 1
        settle()
        XCTAssertGreaterThanOrEqual(counter.counts.values.reduce(0, +), 3)
    }

    // MARK: Stable keys

    func testStableHashIsDeterministic() {
        // FNV-1a of the key string, worked out here: the same in another launch, which Swift's seeded hash would not be.
        var h: UInt64 = 0xcbf2_9ce4_8422_2325
        for b in "s:item-1".utf8 { h ^= UInt64(b); h = h &* 0x100_0000_01b3 }
        XCTAssertEqual(stableHash(AnyHashable("item-1")), Int(truncatingIfNeeded: h))
        XCTAssertEqual(stableKeyString(AnyHashable(5)), "i:5")
        XCTAssertNil(stableKeyString(AnyHashable(UnstableKey())))
    }
}

private struct UnstableKey: Hashable {}
