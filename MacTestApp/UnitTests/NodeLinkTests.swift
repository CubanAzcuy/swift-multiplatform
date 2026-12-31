#if DEBUG
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformMaterial3

/// Elements and layers are pointed at through their link: never by a `weak` reference, which slows down every use of them.
@MainActor
final class NodeLinkTests: XCTestCase {
    func testElementsAndLayersCountTheirReferencesFast() throws {
        try runComposeUiTest(size: CGSize(width: 390, height: 640)) { t in
            let n = mutableStateOf(0)
            try t.setContent {
                Column(Modifier.fillMaxSize().padding(8).verticalScroll(rememberScrollState())) {
                    for i in 0..<6 {
                        Row(Modifier.fillMaxWidth().background(Color(0.9, 0.9, 1), shape: RoundedCornerShape(8)).padding(6)) {
                            Text("Row \(i), \(n.value)")
                            Box(Modifier.size(20).graphicsLayer { $0.alpha = n.value == 0 ? 1 : 0.5 }.drawBehind { s in s.drawRect(Color(1, 0, 0)) })
                            Box(Modifier.size(20).clickable {})
                        }
                    }
                }
            }
            try t.waitForIdle()
            _ = try t.onRoot().captureToImage()
            n.value = 1
            try t.waitForIdle()
            let root = try XCTUnwrap(t.view).rootNode
            var nodes = 0, slow: [String] = [], layers = 0, slowLayers = 0
            func visit(_ n: LayoutNode) {
                nodes += 1
                if self.countsInTable(n) { slow.append("\(n.kind)") }
                for case let l? in n.slots.flatMap({ [$0?.layer, $0?.inner] }) + [n.isolationLayer] {
                    layers += 1
                    if self.countsInTable(l) { slowLayers += 1 }
                }
                n.children.forEach(visit)
            }
            visit(root)
            XCTAssertGreaterThan(nodes, 24)
            XCTAssertGreaterThan(layers, 6)
            XCTAssertEqual(slow, [])
            XCTAssertEqual(slowLayers, 0)
        }
    }

    func testAWeakReferenceIsSeen() {
        let node = LayoutNode(kind: .spacer)
        XCTAssertFalse(countsInTable(node))
        weak var w = node
        XCTAssertNotNil(w)
        XCTAssertTrue(countsInTable(node))
    }

    func testALinkIsEmptyWhenItsNodeIsGone() {
        struct Holder { @WeakNode var node: LayoutNode?; @WeakNode var layer: RenderNode? }
        var h = Holder()
        XCTAssertNil(h.node)
        do {
            let node = LayoutNode(kind: .spacer), layer = RenderNode(role: .isolation, node: node)
            h.node = node; h.layer = layer
            XCTAssertTrue(h.node === node)
            XCTAssertTrue(h.layer?.node === node)
        }
        XCTAssertNil(h.node)
        XCTAssertNil(h.layer)
    }

    /// An app may let go of a `GraphicsLayer` on another thread while the main thread looks for it.
    func testARecordedLayerCanGoOnAnyThread() {
        for _ in 0..<2000 {
            var layer: RenderNode? = RenderNode(recorded: ())
            struct Holder { @WeakNode var layer: RenderNode? }
            let h = Holder(layer: layer), gone = expectation(description: "gone")
            let box = Unmanaged.passRetained(layer!)
            layer = nil
            DispatchQueue.global().async { box.release(); gone.fulfill() }
            for _ in 0..<20 { _ = h.layer?.bounds }
            wait(for: [gone], timeout: 5)
            XCTAssertNil(h.layer)
        }
    }

    /// The object's reference counts have moved to a table beside it (the two highest bits of the word after its type).
    private nonisolated func countsInTable(_ o: AnyObject) -> Bool {
        Unmanaged.passUnretained(o).toOpaque().load(fromByteOffset: 8, as: UInt64.self) >> 62 == 3
    }
}
#endif
