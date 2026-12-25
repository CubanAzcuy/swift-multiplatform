import XCTest
@testable import SwiftMultiplatformRuntime

// MARK: - Test node tree

final class TNode {
    let name: String
    var text = ""
    var children: [TNode] = []
    init(_ name: String) { self.name = name }
    var texts: [String] { children.map(\.text) }
}

final class TApplier: Applier {
    let root: TNode
    var ops: [String] = []
    init(_ root: TNode) { self.root = root }
    func insert(parent: AnyObject, index: Int, node: AnyObject) {
        (parent as! TNode).children.insert(node as! TNode, at: index); ops.append("insert")
    }
    func remove(parent: AnyObject, index: Int, count: Int) {
        (parent as! TNode).children.removeSubrange(index..<(index + count)); ops.append("remove")
    }
    func move(parent: AnyObject, from: Int, to: Int, count: Int) {
        let p = parent as! TNode
        let chunk = Array(p.children[from..<(from + count)])
        p.children.removeSubrange(from..<(from + count))
        p.children.insert(contentsOf: chunk, at: to)
        ops.append("move")
    }
    func clear() { root.children.removeAll() }
}

func Leaf(_ text: String, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    let c = Composer.current!
    let node = c.startNode(siteKey(file, line, column)) { TNode("leaf") } as! TNode
    c.recordUpdate { node.text = text }
    c.endNode()
}

/// A skippable composable: runs its body only when `text` changes.
var labelRuns: [String: Int] = [:]
func Label(_ text: String, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [text]) {
        labelRuns[text, default: 0] += 1
        Leaf(text)
    }
}

final class Counter: RememberObserver {
    static var remembered = 0
    static var forgotten = 0
    let id: Int
    init(_ id: Int) { self.id = id }
    func onRemembered() { Counter.remembered += 1 }
    func onForgotten() { Counter.forgotten += 1 }
}

final class ComposerTests: XCTestCase {
    var root: TNode!
    var applier: TApplier!
    var recomposer: Recomposer!
    var composition: Composition!

    override func setUp() {
        root = TNode("root")
        applier = TApplier(root)
        recomposer = Recomposer()
        composition = Composition(rootNode: root, applier: applier, recomposer: recomposer)
        labelRuns = [:]
        Counter.remembered = 0
        Counter.forgotten = 0
    }

    /// A component that passes its own place on gives a node and a remembered value one key. When the node appears before the
    /// value (a menu's preview, 2026-12-23), it must be a new node, not the value; and the value must live on.
    func testANodeIsNeverTakenForARememberedValueWithItsKey() {
        let shown = mutableStateOf(false)
        var values: [TNode] = []
        composition.setContent {
            if shown.value { Leaf("node", line: 1, column: 1) }
            values.append(remember(line: 1, column: 1) { TNode("value") })
        }
        shown.value = true
        recomposer.performRecompose()
        XCTAssertEqual(root.texts, ["node"])
        XCTAssertEqual(root.children.first?.name, "leaf")
        shown.value = false
        recomposer.performRecompose()
        XCTAssertEqual(root.texts, [])
        XCTAssertEqual(values.count, 3)
        XCTAssertTrue(values.allSatisfy { $0 === values[0] })
    }

    override func tearDown() {
        composition.dispose()
        recomposer.cancel()
    }

    private func frame() {
        recomposer.performRecompose()
        composition.slotTable.validate()
    }

    func testInitialCompositionBuildsNodesAndValidTable() {
        composition.setContent {
            Leaf("a")
            Leaf("b")
            Leaf("c")
        }
        XCTAssertEqual(root.texts, ["a", "b", "c"])
        composition.slotTable.validate()
    }

    func testStateWriteRecomposesOnlyTheReadingScope() {
        let a = mutableStateOf(0), b = mutableStateOf(0)
        var runsA = 0, runsB = 0
        composition.setContent {
            Restartable { runsA += 1; Leaf("a\(a.value)") }
            Restartable { runsB += 1; Leaf("b\(b.value)") }
        }
        a.value = 1
        frame()
        XCTAssertEqual(runsA, 2)
        XCTAssertEqual(runsB, 1)
        XCTAssertEqual(root.texts, ["a1", "b0"])
    }

    func testStrongSkippingSkipsUnchangedChildren() {
        let n = mutableStateOf(0)
        composition.setContent {
            Label("fixed")
            Label("n=\(n.value)")
        }
        n.value = 1
        frame()
        XCTAssertEqual(labelRuns["fixed"], 1, "unchanged parameters must skip")
        XCTAssertEqual(labelRuns["n=1"], 1)
        XCTAssertEqual(root.texts, ["fixed", "n=1"])
    }

    func testCallbackIdentityIsStableAndAlwaysLatest() {
        let n = mutableStateOf(0)
        var seen: [Callback] = []
        var fired: [Int] = []
        composition.setContent {
            let value = n.value
            let cb = rememberCallback { fired.append(value) }
            seen.append(cb)
        }
        n.value = 5
        frame()
        XCTAssertTrue(seen[0] === seen[1], "memoized lambda keeps identity")
        seen[0]()
        XCTAssertEqual(fired, [5], "old reference invokes the latest closure")
    }

    func testKeyedReorderMovesGroupsAndKeepsRememberedState() {
        let items = mutableStateOf([1, 2, 3])
        var objects: [Int: ObjectIdentifier] = [:]
        composition.setContent {
            for i in items.value {
                key(i) {
                    let obj = remember { Counter(i) }
                    objects[i] = objects[i] ?? ObjectIdentifier(obj)
                    XCTAssertEqual(objects[i], ObjectIdentifier(obj))
                    Leaf("\(i)")
                }
            }
        }
        let nodesBefore = root.children.map { ObjectIdentifier($0) }
        applier.ops.removeAll()
        items.value = [3, 1, 2]
        frame()
        XCTAssertEqual(root.texts, ["3", "1", "2"])
        XCTAssertEqual(Set(root.children.map { ObjectIdentifier($0) }), Set(nodesBefore), "nodes moved, not recreated")
        XCTAssertFalse(applier.ops.contains("insert"))
        XCTAssertEqual(Counter.forgotten, 0)
    }

    func testRemovingAGroupForgetsItsRememberedValuesAndNodes() {
        let show = mutableStateOf(true)
        var disposed = 0
        composition.setContent {
            if show.value {
                DisposableEffect("k") { { disposed += 1 } }
                _ = remember { Counter(1) }
                Leaf("shown")
            }
            Leaf("always")
        }
        XCTAssertEqual(Counter.remembered, 1)
        show.value = false
        frame()
        XCTAssertEqual(disposed, 1)
        XCTAssertEqual(Counter.forgotten, 1)
        XCTAssertEqual(root.texts, ["always"])
    }

    func testRememberKeysRecompute() {
        let k = mutableStateOf(1)
        var computed = 0
        composition.setContent {
            _ = remember(k.value) { computed += 1; return k.value }
        }
        k.value = 2
        frame()
        XCTAssertEqual(computed, 2)
    }

    func testReuseKeepsNodesButResetsRememberedState() {
        var effects = 0, disposals = 0
        func item(_ name: String) -> () -> Void {
            return {
                DisposableEffect(name) { effects += 1; return { disposals += 1 } }
                Leaf(name)
            }
        }
        composition.setContent(item("x"))
        let node = root.children[0]
        composition.deactivate()
        XCTAssertEqual(disposals, 1, "deactivation forgets remembered observers")
        composition.setContentWithReuse(item("y"))
        XCTAssertTrue(root.children[0] === node, "node tree is reused")
        XCTAssertEqual(root.texts, ["y"])
        XCTAssertEqual(effects, 2)
        composition.slotTable.validate()
    }

    func testCompositionLocalChangeReachesSkippedReaders() {
        let Local = compositionLocalOf { "default" }
        let v = mutableStateOf("one")
        composition.setContent {
            CompositionLocalProvider(Local.provides(v.value)) {
                Restartable {             // no parameters: would skip without provider invalidation
                    Leaf(Local.current)
                }
            }
        }
        XCTAssertEqual(root.texts, ["one"])
        v.value = "two"
        frame()
        XCTAssertEqual(root.texts, ["two"])
    }

    func testNestedInvalidScopeInsideSkippedParent() {
        let inner = mutableStateOf(0)
        var outerRuns = 0
        composition.setContent {
            Restartable("stable") {
                outerRuns += 1
                Restartable { Leaf("inner \(inner.value)") }
            }
        }
        inner.value = 1
        frame()
        XCTAssertEqual(outerRuns, 1)
        XCTAssertEqual(root.texts, ["inner 1"])
    }

    func testDerivedStateOnlyInvalidatesOnChange() {
        let n = mutableStateOf(0)
        let isBig = derivedStateOf { n.value > 10 }
        var runs = 0
        composition.setContent {
            Restartable { runs += 1; Leaf(isBig.value ? "big" : "small") }
        }
        n.value = 5
        frame()
        XCTAssertEqual(runs, 1, "derived value unchanged: no recomposition")
        n.value = 11
        frame()
        XCTAssertEqual(runs, 2)
        XCTAssertEqual(root.texts, ["big"])
    }

    func testCallSiteSaltSeparatesKeysFromTheSameSourceLocation() {
        func key() -> Int { siteKey(#fileID, 1, 1) }
        let a = withCallSite(1) { key() }
        let b = withCallSite(2) { key() }
        XCTAssertNotEqual(a, b)
        XCTAssertEqual(a, withCallSite(1) { key() })
    }

    func testRestartScopeReplaysItsCallSiteWhenRecomposedAlone() {
        let n = mutableStateOf(0)
        composition.setContent {
            withCallSite(7) {
                Restartable { Leaf("n=\(n.value)") }
            }
        }
        applier.ops.removeAll()
        n.value = 1
        frame()
        XCTAssertEqual(root.texts, ["n=1"])
        XCTAssertTrue(applier.ops.isEmpty, "same keys on scope-only recomposition: node updated, not re-inserted")
    }

    func testReusedSlotWithDifferentLayoutUsesDistinctKeys() {
        // Two statements whose calls would collide without call-site salt.
        func content(_ variant: Bool) -> () -> Void {
            return {
                // One source place for both: only the call site tells them apart.
                if variant { withCallSite(11) { Leaf("only-in-a", line: 1, column: 1) } }
                withCallSite(12) { Leaf("shared", line: 1, column: 1) }
            }
        }
        composition.setContent(content(true))
        let shared = root.children[1]
        composition.deactivate()
        composition.setContentWithReuse(content(false))
        XCTAssertEqual(root.texts, ["shared"])
        XCTAssertTrue(root.children[0] === shared, "the node of the same call is the one kept")
        composition.slotTable.validate()
    }

    func testInsertInMiddleAndRemoveKeepTableValid() {
        let items = mutableStateOf([1, 2, 3, 4])
        composition.setContent {
            for i in items.value { key(i) { Leaf("\(i)"); _ = remember { i } } }
        }
        items.value = [1, 9, 2, 4]
        frame()
        XCTAssertEqual(root.texts, ["1", "9", "2", "4"])
        items.value = [4]
        frame()
        XCTAssertEqual(root.texts, ["4"])
        items.value = []
        frame()
        XCTAssertEqual(root.texts, [])
    }
}
