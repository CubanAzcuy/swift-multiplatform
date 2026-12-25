import SwiftMultiplatform
import SwiftMultiplatformRuntime
import UIKit

/// Counted by the page, as in the phone's app.
nonisolated(unsafe) var rowBodies = 0

/// `MC_SPEED=dashboard`, `dashboardFull` or `dashboardStill`: only that page, in a window as large as that of Platforms/Android/MiniApp/desktop-app
/// (Compose Multiplatform), and the same line as it prints. Only a release build says something about speed.
enum SpeedPage {
    static func controller() -> UIViewController? {
        guard let page = ProcessInfo.processInfo.environment["MC_SPEED"] else { return nil }
        return ComposeUIViewController {
            LaunchedEffect(true) { clock in await measure(clock) }
            switch page {
            case "dashboardFull": DashboardScreen(cards: 60, live: true, full: true)
            case "dashboardStill": DashboardScreen(cards: 300, live: false, full: false)
            default: DashboardScreen(cards: 60, live: true, full: false)
            }
        }
    }

    static func size(_ scene: UIWindowScene) {
        #if targetEnvironment(macCatalyst)
        let size = CGSize(width: 430, height: 900)
        scene.sizeRestrictions?.minimumSize = size
        scene.sizeRestrictions?.maximumSize = size
        #endif
    }

    /// The whole process, as `ps` counts it.
    private static func cpuSeconds() -> Double {
        var u = rusage()
        getrusage(RUSAGE_SELF, &u)
        return Double(u.ru_utime.tv_sec + u.ru_stime.tv_sec) + Double(u.ru_utime.tv_usec + u.ru_stime.tv_usec) / 1e6
    }

    /// 15 seconds to warm up, then 10 measured.
    private static func measure(_ clock: FrameClock) async {
        for (name, seconds) in [("warmup", 15.0), ("measured", 10.0)] {
            var frames = 0
            let cpu = cpuSeconds(), start = CACurrentMediaTime()
            while CACurrentMediaTime() - start < seconds, !Task.isCancelled { _ = await clock.awaitFrame(); frames += 1 }
            let used = cpuSeconds() - cpu, percent = Int(used * 100 / (CACurrentMediaTime() - start))
            print("\(name) frames=\(frames) cpums=\(String(format: "%.2f", used * 1000 / Double(max(1, frames)))) percent=\(percent)")
            fflush(stdout)
        }
    }
}
