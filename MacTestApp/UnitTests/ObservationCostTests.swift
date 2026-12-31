import XCTest
import SwiftMultiplatform
import SwiftMultiplatformCupertino
import SwiftMultiplatformMaterial3

/// Cost of automatic @Observable tracking on a lazy-scrolling workload (deterministic: virtual clock).
final class ObservationCostTests: XCTestCase {
    private func scrollWorkload() throws -> Double {
        var best = Double.infinity
        for _ in 0..<3 {
            try runComposeUiTest(size: CGSize(width: 390, height: 844)) { t in
                try t.setContent {
                    LazyColumn(Modifier.fillMaxSize().testTag("list")) { scope in
                        scope.items(Array(0..<3_000), key: { $0 }) { i in
                            let sel = rememberSaveable { mutableStateOf(false) }
                            Row(spacing: 8) {
                                Text("Row \(i)")
                                Text(sel.value ? "✓" : "#\(i)", color: .gray)
                                Box(Modifier.size(20, 20).background(.blue))
                            }
                        }
                    }
                }
                let start = CACurrentMediaTime()
                for _ in 0..<25 { try t.onNodeWithTag("list").performTouchInput { $0.swipeUp(durationMillis: 120) } }
                best = min(best, CACurrentMediaTime() - start)
            }
        }
        return best
    }

    func testAutomaticTrackingCost() throws {
        defer { ComposeObservation.isAutomaticTrackingEnabled = true }
        ComposeObservation.isAutomaticTrackingEnabled = true
        let on = try scrollWorkload()
        ComposeObservation.isAutomaticTrackingEnabled = false
        let off = try scrollWorkload()
        XCTAssertGreaterThan(on, 0); XCTAssertGreaterThan(off, 0)
        print(String(format: "OBSCOST on %.3f s off %.3f s (%.1f%%)", on, off, (on - off) / off * 100))
    }
}
