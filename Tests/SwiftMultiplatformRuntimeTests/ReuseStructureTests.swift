import XCTest
@testable import SwiftMultiplatformRuntime

/// Lazy items of one contentType can have different node trees (e.g. "section" items on the
/// Basics screen). Reusing a deactivated composition for different content must produce the same
/// tree as composing that content from scratch.
private func ReuseContainer(_ name: String, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                       _ content: () -> Void) {
    let c = Composer.current!
    let node = c.startNode(siteKey(file, line, column)) { TNode("box") } as! TNode
    c.recordUpdate { node.text = name }
    content()
    c.endNode()
}

/// Mirrors Section(title:) { ... } : an inline container with a title label then content.
private func Section(_ title: String, line: UInt = #line, _ content: () -> Void) {
    ReuseContainer("section", line: line) {
        Label(title)
        content()
    }
}

private let contents: [() -> Void] = [
    { Section("Text") { Label("a"); Label("b"); Label("c"); Label("d"); Label("e") } },
    { Section("Image") {
        ReuseContainer("img") {
            ReuseContainer("sun") { Leaf("s") }
            ReuseContainer("hill") { Leaf("h") }
        }
        Label("caption")
    } },
    { Section("Buttons") {
        ReuseContainer("row") { Label("b1"); Label("b2"); Label("b3") }
        ReuseContainer("row2") { Label("like") }
    } },
    { Label("title only") },
]

private func dump(_ n: TNode, _ depth: Int = 0) -> String {
    String(repeating: " ", count: depth) + "\(n.name):\(n.text)\n" + n.children.map { dump($0, depth + 1) }.joined()
}

final class ReuseStructureTests: XCTestCase {
    private func fresh(_ i: Int) -> String {
        let root = TNode("root")
        let comp = Composition(rootNode: root, applier: TApplier(root), recomposer: nil)
        comp.setContent(contents[i])
        defer { comp.dispose() }
        return dump(root)
    }

    func testReuseWithDifferentStructure() {
        for from in contents.indices {
            for to in contents.indices {
                let root = TNode("root")
                let comp = Composition(rootNode: root, applier: TApplier(root), recomposer: nil)
                comp.setContent(contents[from])
                comp.deactivate()
                comp.setContentWithReuse(contents[to])
                XCTAssertEqual(dump(root), fresh(to), "setContentWithReuse \(from) -> \(to)")
                comp.dispose()
            }
        }
    }

    func testPrecomposedReuseWithDifferentStructure() {
        for from in contents.indices {
            for to in contents.indices {
                let root = TNode("root")
                let comp = Composition(rootNode: root, applier: TApplier(root), recomposer: nil)
                comp.setContent(contents[from])
                comp.deactivate()
                comp.precompose(contents[to], reuse: true).apply()
                XCTAssertEqual(dump(root), fresh(to), "precompose reuse \(from) -> \(to)")
                comp.dispose()
            }
        }
    }

    func testReuseChain() {
        let root = TNode("root")
        let comp = Composition(rootNode: root, applier: TApplier(root), recomposer: nil)
        comp.setContent(contents[0])
        for to in [1, 2, 0, 3, 1, 0, 2, 3, 0] {
            comp.deactivate()
            comp.setContentWithReuse(contents[to])
            XCTAssertEqual(dump(root), fresh(to), "chain -> \(to)")
        }
        comp.dispose()
    }

    func testAbandonedPrecomposeThenReuse() {
        for from in contents.indices {
            for abandoned in contents.indices {
                for to in contents.indices {
                    let root = TNode("root")
                    let comp = Composition(rootNode: root, applier: TApplier(root), recomposer: nil)
                    comp.setContent(contents[from])
                    comp.deactivate()
                    comp.precompose(contents[abandoned], reuse: true).abandon()
                    XCTAssertEqual(dump(root), fresh(from), "abandon must not touch nodes \(from)/\(abandoned)")
                    comp.precompose(contents[to], reuse: true).apply()
                    XCTAssertEqual(dump(root), fresh(to), "abandon \(from)->\(abandoned), then reuse ->\(to)")
                    comp.dispose()
                }
            }
        }
    }

    func testRandomLazyLikeSequences() {
        var rng = SystemRandomNumberGenerator()
        for round in 0..<300 {
            let root = TNode("root")
            let rec = Recomposer()
            let comp = Composition(rootNode: root, applier: TApplier(root), recomposer: rec)
            var current = Int.random(in: 0..<conditional.count, using: &rng)
            comp.setContent(conditional[current])
            // The state of the composition under test: the comparison's compositions append theirs to `toggles` too.
            var mine = current >= contents.count ? toggles.last : nil
            for step in 0..<12 {
                let op = Int.random(in: 0..<4, using: &rng)
                switch op {
                case 0:   // toggle an item's own state, then recompose (tap)
                    mine?.value.toggle()
                    rec.performRecompose()
                case 1:   // scroll out and reuse for another item
                    comp.deactivate()
                    current = Int.random(in: 0..<conditional.count, using: &rng)
                    comp.setContentWithReuse(conditional[current])
                case 2:   // prefetch then abandon
                    comp.deactivate()
                    comp.precompose(conditional[Int.random(in: 0..<conditional.count, using: &rng)], reuse: true).abandon()
                    current = Int.random(in: 0..<conditional.count, using: &rng)
                    comp.setContentWithReuse(conditional[current])
                default:  // prefetch then apply
                    comp.deactivate()
                    current = Int.random(in: 0..<conditional.count, using: &rng)
                    comp.precompose(conditional[current], reuse: true).apply()
                }
                let expectedRoot = TNode("root")
                let fresh = Composition(rootNode: expectedRoot, applier: TApplier(expectedRoot), recomposer: nil)
                if op != 0 { mine = current >= contents.count ? toggles.last : nil }
                forcedExpanded = mine?.value ?? false
                fresh.setContent(conditional[current])
                forcedExpanded = nil
                XCTAssertEqual(dump(root), dump(expectedRoot), "round \(round) step \(step)")
                fresh.dispose()
                if dump(root) != dump(expectedRoot) { comp.dispose(); return }
            }
            comp.dispose()
        }
    }
}

/// Items with item-local state that adds/removes nodes (like MessageRow's `if expanded`).
private var toggles: [MutableState<Bool>] = []
private var forcedExpanded: Bool?

private func Expandable(_ title: String, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [title]) {
        let expanded = remember { mutableStateOf(forcedExpanded ?? false) }
        if toggles.last !== expanded { toggles.append(expanded) }
        ReuseContainer("row") {
            Label(title)
            if expanded.value {
                Label("detail")
                ReuseContainer("extra") { Leaf("x") }
            }
            Label("footer")
        }
    }
}

private let conditional: [() -> Void] = contents + [
    { Expandable("one") },
    { Section("Mixed") { Expandable("two"); Label("after") } },
]

/// Everything in one statement of a @Composable function has the same call site, so what a modifier argument remembers and
/// the node it is for have the same key. When the remembered thing goes away, the node must not be taken for it.
final class SameCallSiteTests: XCTestCase {
    func testNodeAfterVanishedRememberOfTheSameCallSite() {
        for lambda in [false, true] {
            let root = TNode("root"), comp = Composition(rootNode: root, applier: TApplier(root), recomposer: nil)
            for remembers in [true, false, true, false] {
                comp.setContent {
                    let c = Composer.current!
                    if remembers {
                        if lambda { _ = c.rememberLambda(7, {}) } else { _ = c.rememberImpl(7, keys: []) { "remembered" } }
                    }
                    _ = c.startNode(7) { TNode("box") }
                    c.endNode()
                }
                XCTAssertEqual(dump(root), "root:\n box:\n")
            }
            comp.dispose()
        }
    }
}
