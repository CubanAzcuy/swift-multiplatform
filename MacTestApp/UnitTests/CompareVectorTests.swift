import XCTest
import SwiftMultiplatformRuntime
@testable import SwiftMultiplatform

/// Vectors made of composables, against ui 1.13.1's Vector.kt and VectorPainter.kt.
final class CompareVectorTests: XCTestCase {
    private func square(_ x: CGFloat, _ s: CGFloat) -> [PathNode] { PathData { $0.moveTo(x, 0); $0.lineTo(x + s, 0); $0.lineTo(x + s, s); $0.lineTo(x, s); $0.close() } }

    /// State read in the content moves the vector without composing what is around it.
    @MainActor func testAVectorOfComposablesFollowsState() throws {
        let angle = mutableStateOf(CGFloat(0)), second = mutableStateOf(false)
        var painter: VectorPainter?, outer = 0
        try runComposeUiTest(size: CGSize(width: 100, height: 100)) { t in
            try t.setContent {
                outer += 1
                let p = rememberVectorPainter(defaultWidth: 24, defaultHeight: 24, viewportWidth: 48, name: "clock") { w, h in
                    XCTAssertEqual(w, 48); XCTAssertEqual(h, 24)
                    Group(name: "hand", rotation: angle.value, pivotX: 12, pivotY: 12) { Path(pathData: self.square(0, 10), fill: .solid(.red)) }
                    if second.value { Path(pathData: self.square(4, 4), stroke: .solid(.red), strokeLineWidth: 2) }
                }
                painter = p
                Image(painter: p, contentDescription: nil, modifier: Modifier.size(24))
            }
            try t.waitForIdle()
            let root = try XCTUnwrap(painter).root
            XCTAssertEqual(painter?.intrinsicSize, CGSize(width: 24, height: 24))
            let hand = try XCTUnwrap(root.children.first as? GroupComponent)
            XCTAssertEqual(hand.name, "hand"); XCTAssertEqual((hand.children.first as? PathComponent)?.pathData.count, 5)
            let before = outer
            angle.value = 90; second.value = true; try t.waitForIdle()
            XCTAssertEqual(hand.rotation, 90); XCTAssertEqual(root.children.count, 2); XCTAssertTrue(root.children[0] === hand); XCTAssertEqual(outer, before)
            second.value = false; try t.waitForIdle()
            XCTAssertEqual(root.children.count, 1)
        }
    }
    /// The same picture built twice is equal, and its painter is kept.
    func testEqualVectors() {
        func icon(_ fill: Color, mode: BlendMode = .srcIn) -> ImageVector {
            ImageVector.Builder(name: "a", defaultWidth: 24, defaultHeight: 24, viewportWidth: 24, viewportHeight: 24, tintColor: .black, tintBlendMode: mode)
                .group(name: "g", rotate: 10) { $0.path(name: "p", fill: .solid(fill)) { $0.moveTo(1, 1); $0.lineTo(5, 5) } }.build()
        }
        XCTAssertEqual(icon(.red), icon(.red)); XCTAssertEqual(icon(.red).hashValue, icon(.red).hashValue)
        XCTAssertNotEqual(icon(.red), icon(.blue)); XCTAssertNotEqual(icon(.red), icon(.red, mode: .modulate))
        XCTAssertEqual(icon(.red).root.size, 1)
        guard case .group(let g) = icon(.red).root[0] else { return XCTFail() }
        XCTAssertEqual(g.rotation, 10); XCTAssertEqual(g.map { if case .path(let p) = $0 { return p.name } else { return "" } }, ["p"])
    }
    /// 0 to half, moved by three quarters: the last quarter and the first.
    func testATrimmedPathStartsOver() {
        let p = PathComponent()
        p.pathData = PathData { $0.moveTo(0, 0); $0.lineTo(100, 0) }
        p.trimPathEnd = 0.5; p.trimPathOffset = 0.75
        p.updatePath()
        let m = PathMeasure(); m.setPath(p.renderPath, forceClosed: false)
        XCTAssertEqual(p.renderPath.getBounds().width, 100, accuracy: 0.1); XCTAssertEqual(m.length, 25, accuracy: 0.1)
        p.trimPathEnd = 1; p.trimPathOffset = 0; p.updatePath()
        m.setPath(p.renderPath, forceClosed: false); XCTAssertEqual(m.length, 100, accuracy: 0.1)
    }
    func testGroupsMoveAndRemove() {
        let g = GroupComponent(), c = (0..<4).map { i in let p = PathComponent(); p.name = "\(i)"; return p }
        func names() -> String { g.children.map { ($0 as! PathComponent).name }.joined() }
        for (i, p) in c.enumerated() { g.insertAt(i, p) }
        g.move(2, 0, 2); XCTAssertEqual(names(), "2301")
        g.move(0, 4, 1); XCTAssertEqual(names(), "3012")
        var told = 0; g.invalidateListener = { told += 1 }
        c[0].fillAlpha = 0.5; XCTAssertEqual(told, 1)
        g.remove(1, 2); XCTAssertEqual(names(), "32"); told = 0
        c[0].fillAlpha = 1; XCTAssertEqual(told, 0)
    }
    /// A name's config takes the place of the values of its path or group.
    @MainActor func testConfigsByName() throws {
        struct Half: VectorConfig {
            func getOrDefault<T>(_ property: VectorProperty<T>, _ defaultValue: T) -> T {
                if let p = property as? VectorProperty<CGFloat>, p == .FillAlpha || p == .ScaleX { return CGFloat(0.5) as! T }
                return defaultValue
            }
        }
        let image = ImageVector.Builder(name: "a", defaultWidth: 24, defaultHeight: 24, viewportWidth: 24, viewportHeight: 24)
            .group(name: "g") { $0.path(name: "p", fill: .solid(.red)) { $0.moveTo(1, 1); $0.lineTo(5, 5) }; $0.path(name: "q", fill: .solid(.red)) { $0.moveTo(1, 1); $0.lineTo(5, 5) } }.build()
        var painter: VectorPainter?
        try runComposeUiTest(size: CGSize(width: 100, height: 100)) { t in
            try t.setContent { painter = rememberVectorPainter(defaultWidth: 24, defaultHeight: 24) { _, _ in RenderVectorGroup(image.root, configs: ["g": Half(), "q": Half()]) } }
            try t.waitForIdle()
            let g = try XCTUnwrap(painter?.root.children.first as? GroupComponent)
            XCTAssertEqual(g.scaleX, 0.5); XCTAssertEqual(g.children.map { ($0 as! PathComponent).fillAlpha }, [1, 0.5])
        }
    }
}
