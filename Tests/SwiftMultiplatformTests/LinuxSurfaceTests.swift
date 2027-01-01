// SPDX-License-Identifier: Apache-2.0
// LinuxExternalSurface: where its surface goes, and when it is made, moved, told and destroyed, with a window that only notes it.
#if os(Linux)
import XCTest
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
@testable import SwiftMultiplatform

private final class FakeSurfaces: NativeSurfaceSystem {
    var kind = LinuxSurfaceKind.wayland, unit = 1.0, scales = true, fails = false
    private(set) var made = 0, placed: [Int: SurfaceGeometry] = [:], hidden: [Int] = [], destroyed: [Int] = [], stacked: [Int] = []
    var surfaceWindow: (kind: LinuxSurfaceKind, display: UnsafeMutableRawPointer?, unit: Double)? { (kind, nil, unit) }
    func makeSurface(existing: UInt) -> (id: Int, window: UInt, scales: Bool)? {
        made += 1
        return fails ? nil : (made, UInt(100 + made), scales && existing == 0)
    }
    func placeSurface(_ id: Int, _ geometry: SurfaceGeometry) { placed[id] = geometry }
    func hideSurface(_ id: Int) { hidden.append(id) }
    func stackSurfaces(_ ids: [Int]) { stacked = ids }
    func destroySurface(_ id: Int) { destroyed.append(id) }
}

private final class Heard {
    var surfaces: [UInt] = [], frames: [LinuxSurfaceFrame] = [], gone = 0
}

final class LinuxSurfaceTests: XCTestCase {
    private let window = CGSize(width: 400, height: 400)
    private func rect(_ x: Int32, _ y: Int32, _ w: Int32, _ h: Int32) -> SurfaceRect { SurfaceRect(x: x, y: y, width: w, height: h) }
    private func wayland(_ element: CGRect, visible: CGRect? = nil, density: Double = 1, unit: Double = 1, scales: Bool = true) -> SurfaceGeometry? {
        SurfacePlacement.wayland(element: element, visible: visible ?? element, window: window, density: density, unit: unit, scales: scales)
    }

    func testPlacedWhereTheElementIs() {
        let g = wayland(CGRect(x: 10, y: 20, width: 100, height: 50), density: 2, unit: 2)!
        XCTAssertEqual(g.place, rect(10, 20, 100, 50))
        XCTAssertEqual([g.width, g.height], [200, 100])
        XCTAssertEqual(g.content, CGRect(x: 0, y: 0, width: 200, height: 100))
    }

    /// At a fraction of a scale the surface reaches under the pixels around the hole.
    func testFractionsRoundOutwards() {
        let g = wayland(CGRect(x: 10.5, y: 10, width: 100, height: 50), density: 1.5, unit: 1.5)!
        XCTAssertEqual(g.place, rect(10, 10, 101, 50))
        XCTAssertEqual([g.width, g.height], [152, 75])
        XCTAssertEqual(g.content, CGRect(x: 0.75, y: 0, width: 150, height: 75))
    }

    func testCutAtTheWindowsEdge() {
        let right = wayland(CGRect(x: 350, y: 10, width: 100, height: 50))!
        XCTAssertEqual(right.place, rect(350, 10, 50, 50))
        XCTAssertEqual(right.content, CGRect(x: 0, y: 0, width: 100, height: 50))
        let left = wayland(CGRect(x: -30, y: 10, width: 100, height: 50))!
        XCTAssertEqual(left.place, rect(0, 10, 70, 50))
        XCTAssertEqual(left.content, CGRect(x: -30, y: 0, width: 100, height: 50))
    }

    /// Clips don't cut a Wayland surface, Compose's drawing does; all clipped away, it goes.
    func testClips() {
        let element = CGRect(x: 10, y: 10, width: 100, height: 100)
        XCTAssertEqual(wayland(element, visible: CGRect(x: 10, y: 10, width: 100, height: 20))!.place, rect(10, 10, 100, 100))
        XCTAssertNil(wayland(element, visible: .null))
        XCTAssertNil(wayland(CGRect(x: 500, y: 10, width: 100, height: 100)))
    }

    func testAnX11ChildIsShaped() {
        let element = CGRect(x: 10, y: 20, width: 100, height: 50)
        let g = SurfacePlacement.x11(element: element, visible: element, window: window, density: 2,
                                     covers: [CGRect(x: 60, y: 20, width: 50, height: 50)])!
        XCTAssertEqual(g.place, rect(20, 40, 200, 100))
        XCTAssertEqual(g.shape, [rect(0, 0, 100, 100)])
        XCTAssertNil(SurfacePlacement.x11(element: element, visible: element, window: window, density: 2, covers: [element]))
        let around = SurfacePlacement.subtract([CGRect(x: 0, y: 0, width: 30, height: 30)], CGRect(x: 10, y: 10, width: 10, height: 10))
        XCTAssertEqual(around, [CGRect(x: 0, y: 0, width: 30, height: 10), CGRect(x: 0, y: 20, width: 30, height: 10),
                                CGRect(x: 0, y: 10, width: 10, height: 10), CGRect(x: 20, y: 10, width: 10, height: 10)])
    }

    /// What the surface's ancestors clip it to, for a failure's message.
    @MainActor private func clips(_ host: HeadlessHost) -> String {
        var out: [String] = [], queue = [host.view.rootNode]
        while let n = queue.popLast() {
            for step in SemanticsGeometry.steps(n) { out.append("\(n.frame): \(step)") }
            queue.append(contentsOf: n.children)
        }
        return out.joined(separator: "; ")
    }

    @MainActor private func sync(_ host: HeadlessHost) {
        host.settle()
        _ = host.view.nativeSurfaces.sync(host.view, window: window, density: 1)
        host.settle()
        host.view.nativeSurfaces.reap()
    }

    private func surface(_ modifier: Modifier, _ heard: Heard) {
        LinuxExternalSurface(modifier: modifier) { scope, surface, frame in
            heard.surfaces.append(surface.window)
            heard.frames.append(frame)
            scope.onChanged { heard.frames.append($0) }
            scope.onDestroyed { heard.gone += 1 }
        }
    }

    func testMadeMovedHiddenAndDestroyed() {
        MainActor.assumeIsolated {
            let x = mutableStateOf(CGFloat(10)), y = mutableStateOf(CGFloat(0)), shown = mutableStateOf(true)
            let heard = Heard(), fake = FakeSurfaces()
            let host = HeadlessHost(width: 400, height: 400) {
                // The outer Box lets the inner one be 200x100: the window's content is measured to fill it.
                Box {
                    Box(Modifier.empty.size(200, 100).clipToBounds()) {
                        if shown.value { self.surface(Modifier.empty.offset(x: x.value, y: y.value).size(100, 50), heard) }
                    }
                }
            }
            host.view.nativeSurfaces.system = fake
            sync(host)
            XCTAssertEqual(heard.surfaces, [101])
            XCTAssertEqual(fake.placed[1]?.place, rect(10, 0, 100, 50))
            XCTAssertEqual(fake.stacked, [1])
            x.value = 40
            sync(host)
            XCTAssertEqual(fake.placed[1]?.place, rect(40, 0, 100, 50))
            XCTAssertEqual(heard.frames.count, 1, "a move alone is nothing to the renderer")
            y.value = 200
            sync(host)
            XCTAssertEqual(heard.frames.last?.isVisible, false, "placed \(String(describing: fake.placed[1])), clips \(self.clips(host))")
            XCTAssertEqual(fake.hidden, [1])
            y.value = 0
            sync(host)
            XCTAssertEqual(heard.frames.last?.isVisible, true)
            shown.value = false
            sync(host)
            XCTAssertEqual(heard.gone, 1)
            XCTAssertEqual(fake.destroyed, [1])
            XCTAssertEqual(fake.made, 1)
            host.close()
        }
    }

    func testStackedInDrawOrder() {
        MainActor.assumeIsolated {
            let first = mutableStateOf(false)
            let heard = Heard(), fake = FakeSurfaces()
            let host = HeadlessHost(width: 400, height: 400) {
                Box {
                    self.surface(Modifier.empty.zIndex(first.value ? 1 : 0).size(100, 50), heard)
                    self.surface(Modifier.empty.size(100, 50), heard)
                }
            }
            host.view.nativeSurfaces.system = fake
            sync(host)
            XCTAssertEqual(fake.stacked, [1, 2])
            first.value = true
            sync(host)
            XCTAssertEqual(fake.stacked, [2, 1])
            host.close()
        }
    }

    func testAWindowThatCannotIsAskedOnce() {
        MainActor.assumeIsolated {
            let heard = Heard(), fake = FakeSurfaces()
            fake.fails = true
            let host = HeadlessHost(width: 400, height: 400) { self.surface(Modifier.empty.size(100, 50), heard) }
            host.view.nativeSurfaces.system = fake
            sync(host); sync(host)
            XCTAssertEqual(fake.made, 1)
            XCTAssertEqual(heard.surfaces, [])
            host.close()
        }
    }

    #if canImport(SwiftMultiplatformSkia)
    /// The punch-out: transparent where the surface is, and what is drawn over it stays.
    func testTheHole() {
        MainActor.assumeIsolated {
            let heard = Heard(), fake = FakeSurfaces()
            let host = SkiaHost(width: 400, height: 400, density: 1) {
                Box(Modifier.empty.fillMaxSize().background(Color(1, 0, 0))) {
                    self.surface(Modifier.empty.offset(x: 100, y: 100).size(100, 100), heard)
                    Box(Modifier.empty.offset(x: 100, y: 100).size(20, 20).background(Color(0, 0, 1)))
                }
            }
            host.view.nativeSurfaces.system = fake
            host.advance(64)
            XCTAssertEqual(host.pixel(150, 150), 0xFFFF0000, "no surface yet, no hole")
            _ = host.view.nativeSurfaces.sync(host.view, window: window, density: 1)
            host.advance(64)
            XCTAssertEqual(host.pixel(150, 150) >> 24, 0)
            XCTAssertEqual(host.pixel(110, 110), 0xFF0000FF)
            XCTAssertEqual(host.pixel(50, 50), 0xFFFF0000)
            host.close()
        }
    }
    #endif
}
#endif
