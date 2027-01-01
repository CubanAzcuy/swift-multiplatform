// A new modifier chain on an element: what is kept, updated and drawn. The shortcuts for chains that keep their shape answer as the long way.
#if canImport(UIKit) || os(Android) || os(Linux)
import XCTest
import SwiftMultiplatformRuntime
@testable import SwiftMultiplatform

private final class Log { var all: [String] = [] }

private final class TagNode: ModifierNode {
    var value = 0
    var log: Log?
    override func onAttach() { log?.all.append("attach") }
    override func onDetach() { log?.all.append("detach \(value)") }
}
private struct Tag: ModifierNodeElement {
    let value: Int, log: Log
    static func == (a: Tag, b: Tag) -> Bool { a.value == b.value }
    func create() -> TagNode { let n = TagNode(); n.log = log; return n }
    func update(_ node: TagNode) { node.value = value; log.all.append("update \(value)") }
}
private final class OtherNode: ModifierNode {}
private struct Other: ModifierNodeElement {
    func create() -> OtherNode { OtherNode() }
    func update(_ node: OtherNode) {}
}

@MainActor
final class ModifierUpdateTests: XCTestCase {
    private func slotsAddress(_ n: LayoutNode) -> UnsafeRawPointer? { n.slots.withUnsafeBufferPointer { UnsafeRawPointer($0.baseAddress) } }

    /// Same kinds at every place: the nodes stay, only the one whose element changed is updated, and no new list of places is made.
    func testAChainOfTheSameShapeIsUpdatedInPlace() {
        let log = Log(), node = LayoutNode(kind: .box(.topStart))
        node.setModifier(Modifier.empty.then(Tag(value: 1, log: log)).padding(4).then(Tag(value: 2, log: log)))
        XCTAssertEqual(log.all, ["attach", "update 1", "attach", "update 2"])
        let first = node.slots[0]?.custom, second = node.slots[2]?.custom, places = slotsAddress(node)
        log.all = []
        node.setModifier(Modifier.empty.then(Tag(value: 1, log: log)).padding(8).then(Tag(value: 3, log: log)))
        XCTAssertEqual(log.all, ["update 3"])
        XCTAssertTrue(node.slots[0]?.custom === first)
        XCTAssertTrue(node.slots[2]?.custom === second)
        XCTAssertNil(node.slots[1])
        XCTAssertEqual(slotsAddress(node), places)
    }

    /// Another kind at one place: its node goes and a new one comes, the other stays.
    func testAChainOfAnotherShapeIsDiffed() {
        let log = Log(), node = LayoutNode(kind: .box(.topStart))
        node.setModifier(Modifier.empty.then(Tag(value: 1, log: log)).then(Tag(value: 2, log: log)))
        let first = node.slots[0]?.custom, second = node.slots[1]?.custom
        log.all = []
        node.setModifier(Modifier.empty.then(Tag(value: 1, log: log)).then(Other()))
        XCTAssertEqual(log.all, ["detach 2"])
        XCTAssertTrue(node.slots[0]?.custom === first)
        XCTAssertTrue(node.slots[1]?.custom is OtherNode)
        XCTAssertFalse(second?.isAttached ?? true)
    }

    /// New values of a graphicsLayer go into the layer there is; a chain without it has none.
    func testALayerIsKeptWhileItsElementIs() {
        var scope = GraphicsLayerScope()
        let node = LayoutNode(kind: .box(.topStart))
        node.setModifier(Modifier.empty.graphicsLayer(scope).padding(1))
        XCTAssertEqual(node.layers.count, 1)
        let layer = node.layers.first
        scope.alpha = 0.5
        node.setModifier(Modifier.empty.graphicsLayer(scope).padding(1))
        XCTAssertTrue(node.layers.first === layer)
        XCTAssertEqual(layer?.props.alpha, 0.5)
        node.setModifier(Modifier.empty.padding(1))
        XCTAssertEqual(node.layers.count, 0)
    }
}
#endif
