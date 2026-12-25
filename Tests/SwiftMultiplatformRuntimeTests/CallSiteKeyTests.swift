import XCTest
import SwiftMultiplatformRuntime

private var recorded: [Int] = []
private func probe(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    recorded.append(siteKey(file, line, column))
}

@Composable
private func Probes() {
    probe()
    probe()
    probe(); probe()
}

/// Inside a @Composable body the compiler resolves every #line/#column default to the macro's
/// attachment point. The macro's call-site salt must still give each call its own group key.
final class CallSiteKeyTests: XCTestCase {
    func testCallsInsideComposableBodyKeepDistinctLocations() {
        recorded = []
        let root = TNode("root")
        let comp = Composition(rootNode: root, applier: TApplier(root), recomposer: nil)
        comp.setContent { Probes() }
        defer { comp.dispose() }
        XCTAssertEqual(recorded.count, 4)
        XCTAssertEqual(Set(recorded).count, 4, "keys: \(recorded)")
        // Deterministic: another composition of the same code yields the same keys.
        let first = recorded
        recorded = []
        let root2 = TNode("root")
        let comp2 = Composition(rootNode: root2, applier: TApplier(root2), recomposer: nil)
        comp2.setContent { Probes() }
        comp2.dispose()
        XCTAssertEqual(recorded, first)
    }
}

private var tickRuns = 0
@Composable private func Tick(_ text: String) { tickRuns += 1 }
@Composable private func Branches(_ flag: MutableState<Bool>) { if flag.value { Tick("x") } else { Tick("x") } }
@Composable private func Loop(_ out: @escaping (Int) -> Void) { for i in 0..<3 { out(remember { i }) } }

/// 058-17
final class CallSiteGroupTests: XCTestCase {
    func testEachBranchHasItsOwnGroup() {
        tickRuns = 0
        let flag = mutableStateOf(true), recomposer = Recomposer(), root = TNode("root")
        let comp = Composition(rootNode: root, applier: TApplier(root), recomposer: recomposer)
        defer { comp.dispose() }
        comp.setContent { Branches(flag) }
        flag.value = false
        Snapshot.sendApplyNotifications()
        recomposer.performRecompose()
        XCTAssertEqual(tickRuns, 2)
    }
    func testEachTurnOfALoopRemembersItsOwn() {
        var seen: [Int] = []
        let root = TNode("root"), comp = Composition(rootNode: root, applier: TApplier(root), recomposer: nil)
        comp.setContent { Loop { seen.append($0) } }
        comp.dispose()
        XCTAssertEqual(seen, [0, 1, 2])
    }
}

/// Keys that are the same in the next launch, as Kotlin's enums and data classes are.
final class StableKeyPartsTests: XCTestCase {
    enum Tab: Hashable { case home, search(String), pair(Int, Tab2) }
    enum Tab2: Hashable { case one, two }
    struct Route: Hashable { var id: Int, tab: Tab, note: String? }
    final class Thing: Hashable {
        static func == (a: Thing, b: Thing) -> Bool { a === b }
        func hash(into h: inout Hasher) { h.combine(ObjectIdentifier(self)) }
    }
    struct Holder: Hashable { var thing: Thing }

    func testEnumsAndStructsHaveAKeyFromTheirParts() {
        XCTAssertEqual(stableKeyString(Tab.home), "e:Tab:home")
        XCTAssertEqual(stableKeyString(Tab.search("a")), "p:Tab:search:3:s:a,")
        XCTAssertNotNil(stableKeyString(Route(id: 1, tab: .pair(2, .two), note: nil)))
        XCTAssertNil(stableKeyString(Holder(thing: Thing())))
        let keys: [AnyHashable] = [Tab.home, Tab.search("a"), Tab.search("b"), Tab.pair(1, .one), Tab.pair(1, .two), Tab2.one,
                                   Route(id: 1, tab: .home, note: nil), Route(id: 1, tab: .home, note: ""), Route(id: 1, tab: .home, note: "x")]
        XCTAssertEqual(Set(keys.map(stableHash)).count, keys.count)
        XCTAssertEqual(stableHash(Tab.search("a")), stableHash(Tab.search("a")))
    }
}
