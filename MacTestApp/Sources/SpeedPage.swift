import SwiftMultiplatform
import SwiftMultiplatformCupertino
import SwiftMultiplatformRuntime
import UIKit

/// Counted by the page, as in the phone's app.
nonisolated(unsafe) var rowBodies = 0

/// The document page's colours and header, as the phone's app has them (Feed.swift and App.swift there).
let ink = Color(0xFF1D1B20), soft = Color(0xFF49454F)

@Composable
func Header() {
    let t = rememberInfiniteTransition()
    let angle = t.animateFloat(initialValue: 0, targetValue: 360, animationSpec: infiniteRepeatable(.tween(durationMillis: 3000, easing: .linear)))
    Row(Modifier.empty.fillMaxWidth().height(64).background(Color(0xFFF3EDF7)).padding(horizontal: 16), spacing: 12, verticalAlignment: .center) {
        Box(Modifier.empty.graphicsLayer { $0.rotationZ = CGFloat(angle.value) }.size(32).background(Color(0xFF6650A4), shape: .rounded(8)))
        BasicText("Swift Compose on Android", style: TextStyle(size: 20, role: .semibold).copy(color: .black))
    }
}

/// `MC_SPEED=dashboard`, `dashboardFull`, `dashboardStill` or `document`: only that page, in a window as large as that of Platforms/Android/MiniApp/desktop-app
/// (Compose Multiplatform), and the same line as it prints. Only a release build says something about speed.
enum SpeedPage {
    static func controller() -> UIViewController? {
        guard let page = ProcessInfo.processInfo.environment["MC_SPEED"] else { return nil }
        if page == "document" { loadDocument() }
        let controller = ComposeUIViewController {
            LaunchedEffect(true) { clock in await measure(clock) }
            switch page {
            case "document": Markdown(autoScroll: true)
            case "dashboardFull": DashboardScreen(cards: 60, live: true, full: true)
            case "dashboardStill": DashboardScreen(cards: 300, live: false, full: false)
            default: DashboardScreen(cards: 60, live: true, full: false)
            }
        }
        shown = controller
        return controller
    }

    nonisolated(unsafe) private static weak var shown: ComposeUIViewController?

    /// Frames sent to the screen so far. `frames` counts ticks of the frame clock, drawn or not.
    @MainActor
    private static func presented() -> Int { shown?.composeView?.renderedFrameCount ?? 0 }

    private static func loadDocument() {
        blocks = parseMarkdown(try! String(contentsOf: Bundle.main.url(forResource: "doc", withExtension: "md")!, encoding: .utf8))
        print("document blocks=\(blocks.count) characters=\(shownCharacters(blocks))")
        fflush(stdout)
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

    /// Cycles and instructions of the whole process: its milliseconds grow when the system slows the processor down, these don't.
    private static func work() -> (cycles: Double, instructions: Double) {
        typealias Usage = @convention(c) (Int32, Int32, UnsafeMutableRawPointer) -> Int32
        guard let f = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "proc_pid_rusage") else { return (0, 0) }
        var v = [UInt64](repeating: 0, count: 64)       // rusage_info_v4: 16 bytes, then numbers
        guard v.withUnsafeMutableBytes({ unsafeBitCast(f, to: Usage.self)(getpid(), 4, $0.baseAddress!) }) == 0 else { return (0, 0) }
        return (Double(v[32]), Double(v[31]))
    }

    /// 15 seconds to warm up, then 10 measured.
    private static func measure(_ clock: FrameClock) async {
        for (name, seconds) in [("warmup", 15.0), ("measured", 10.0)] {
            var frames = 0
            let drawn = await presented()
            let before = work(), cpu = cpuSeconds(), start = CACurrentMediaTime()
            while CACurrentMediaTime() - start < seconds, !Task.isCancelled { _ = await clock.awaitFrame(); frames += 1 }
            let used = cpuSeconds() - cpu, percent = Int(used * 100 / (CACurrentMediaTime() - start))
            let after = work(), lasted = CACurrentMediaTime() - start
            let shownFrames = await presented() - drawn
            print("\(name) frames=\(frames) cpums=\(String(format: "%.2f", used * 1000 / Double(max(1, frames)))) percent=\(percent) mcycles=\(String(format: "%.2f", (after.cycles - before.cycles) / 1e6 / Double(max(1, frames)))) minstructions=\(String(format: "%.2f", (after.instructions - before.instructions) / 1e6 / Double(max(1, frames)))) presented=\(shownFrames) presentedPerSecond=\(String(format: "%.1f", Double(shownFrames) / lasted))")
            fflush(stdout)
        }
    }
}
