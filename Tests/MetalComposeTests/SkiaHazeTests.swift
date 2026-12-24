// SPDX-License-Identifier: Apache-2.0
// Blur and glass as the Skia player draws them: what lies behind is mixed where they are, and nowhere else.
#if os(Linux) && canImport(ComposeSkia)
import XCTest
import MetalComposeRuntime
@testable import MetalCompose

final class SkiaHazeTests: XCTestCase {
    /// Red on the left, blue on the right, and `effect` over the middle. Returns the pixels beside the seam.
    private func seam(_ effect: @escaping (HazeState) -> Modifier) -> (inside: UInt32, outside: UInt32) {
        MainActor.assumeIsolated {
            let host = SkiaHost(width: 200, height: 200, density: 1) {
                let state = rememberHazeState()
                Box(Modifier.empty.size(200, 200)) {
                    Row(Modifier.empty.fillMaxSize().hazeSource(state)) {
                        Box(Modifier.empty.size(100, 200).background(Color(0xFFFF0000))) {}
                        Box(Modifier.empty.size(100, 200).background(Color(0xFF0000FF))) {}
                    }
                    Box(Modifier.empty.align(.center).size(100, 100).then(effect(state))) {}
                }
            }
            defer { host.close() }
            host.advance(500)
            return (host.pixel(96, 100), host.pixel(96, 10))
        }
    }
    private func blue(_ argb: UInt32) -> Int { Int(argb & 255) }

    func testBlurMixesWhatLiesBehind() {
        let p = seam { Modifier.empty.hazeBlur($0, style: HazeBlurStyle { $0.blurRadius(20); $0.noiseFactor(0) }) }
        XCTAssertEqual(p.outside, 0xFFFF0000, "sharp outside")
        XCTAssertGreaterThan(blue(p.inside), 40, "blue has run over the seam")
        XCTAssertLessThan(blue(p.inside), 215)
    }
    func testGlassShowsWhatLiesBehind() {
        let p = seam { Modifier.empty.hazeGlass($0) }
        XCTAssertEqual(p.outside, 0xFFFF0000)
        XCTAssertNotEqual(p.inside, 0xFFFF0000, "not as if there were nothing")
        XCTAssertNotEqual(p.inside, 0xFFFFFFFF, "and not empty")
    }
}
#endif
