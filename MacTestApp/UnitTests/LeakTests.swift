#if DEBUG   // @testable needs a testable (Debug) build
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformLab

/// Leaving a screen frees its view and its whole tree.
final class LeakTests: XCTestCase {
    func testScreensAreFreed() throws {
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        var leaked: [String] = []
        let player = VideoPlayerController()      // the app's: it outlives the pages
        #if targetEnvironment(macCatalyst)
        let skipped: [LabScreen] = [.compare]     // its UIStepper stops the Mac app
        #else
        let skipped: [LabScreen] = []
        #endif
        for screen in LabScreen.allCases where !skipped.contains(screen) {
            weak var view: ComposeView?
            weak var root: LayoutNode?
            weak var child: LayoutNode?
            var made = false
            autoreleasepool {
                let window = UIWindow(windowScene: scene)
                window.frame = CGRect(x: 0, y: 0, width: 402, height: 700)
                let host = UIViewController()
                window.rootViewController = host
                window.isHidden = false
                let content = screen.content
                if let v = ComposeView(content: { CompositionLocalProvider(LocalVideoPlayer.provides(player)) { content() } }) {
                    made = true
                    v.frame = window.bounds
                    host.view.addSubview(v)
                    view = v; root = v.rootNode
                    RunLoop.main.run(until: Date().addingTimeInterval(0.35))
                    child = v.rootNode.children.first
                    XCTAssertNotNil(child, "\(screen): nothing composed")
                    v.performScrollDrag(at: CGPoint(x: 200, y: 500), delta: -300, vertical: true, releaseVelocity: -900)
                    RunLoop.main.run(until: Date().addingTimeInterval(0.35))
                    v.removeFromSuperview()
                }
                window.isHidden = true
                window.rootViewController = nil
            }
            XCTAssertTrue(made, "\(screen): no ComposeView")
            let deadline = Date().addingTimeInterval(1.5)
            while view != nil || root != nil || child != nil, Date() < deadline { RunLoop.main.run(until: Date().addingTimeInterval(0.05)) }
            // MC_LEAK_HOLD=1: stop here so `leaks --trace=<address> <pid>` can show what holds the view.
            if let v = view, ProcessInfo.processInfo.environment["MC_LEAK_HOLD"] != nil {
                print("LEAKHOLD \(ProcessInfo.processInfo.processIdentifier) \(Unmanaged.passUnretained(v).toOpaque())"); fflush(stdout)
                Thread.sleep(forTimeInterval: 45)
                XCTFail("leaked: \(screen)")
                return
            }
            if view != nil { leaked.append("\(screen): view") } else if root != nil { leaked.append("\(screen): root node") }
            else if child != nil { leaked.append("\(screen): layout nodes") }
        }
        XCTAssertEqual(leaked, [])
    }

    /// What content remembers and what its effect holds is let go when the content leaves.
    func testRememberedObjectAndEffectAreFreed() throws {
        final class Probe {}
        weak var probe: Probe?
        let show = mutableStateOf(true)
        try runComposeUiTest { t in
            try t.setContent {
                if show.value {
                    let p = remember { Probe() }
                    probe = p
                    LaunchedEffect(0) { _ in _ = p; try? await Task.sleep(nanoseconds: 60_000_000_000) }
                }
            }
            try t.waitForIdle()
            XCTAssertNotNil(probe)
            show.value = false
            try t.waitForIdle()
            let deadline = Date().addingTimeInterval(1.5)
            while probe != nil, Date() < deadline { RunLoop.main.run(until: Date().addingTimeInterval(0.05)) }
            XCTAssertNil(probe)
        }
    }
}
#endif
