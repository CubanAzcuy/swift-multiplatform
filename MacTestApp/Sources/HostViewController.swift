import UIKit
import SwiftMultiplatform
import SwiftMultiplatformCupertino

/// Hosts one ComposeView with a floating frame-monitor panel in the top-right corner.
import UniformTypeIdentifiers

final class HostViewController: UIViewController, UIDocumentPickerDelegate, UIGestureRecognizerDelegate {
    private var pickedMarkdown: ((String, String) -> Void)?

    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
        guard let url = urls.first else { return }
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: url) else { return }
        pickedMarkdown?(url.lastPathComponent, String(decoding: data, as: UTF8.self))
    }

    private func presentMarkdownPicker(_ done: @escaping (String, String) -> Void) {
        guard !stressEnabled else { return }   // fuzzer taps must not open modal UI
        pickedMarkdown = done
        var types: [UTType] = [.plainText, .text]
        if let md = UTType(filenameExtension: "md") { types.insert(md, at: 0) }
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: types, asCopy: true)
        picker.delegate = self
        present(picker, animated: true)
    }

    private var composeView: ComposeView?
    /// App-scoped: outlives every screen's ComposeView (provided as LocalVideoPlayer).
    let videoPlayer = VideoPlayerController()
    private let monitor = FrameMonitorPanel()
    private var timer: Timer?
    private var current: LabScreen?

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        // MC_STYLE=light|dark
        if let style = ProcessInfo.processInfo.environment["MC_STYLE"] { view.window?.overrideUserInterfaceStyle = style == "light" ? .light : .dark }
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        // Every screen can be checked in both appearances (shadows hardly show on black).
        let appearance = UIBarButtonItem(primaryAction: UIAction(image: UIImage(systemName: "circle.lefthalf.filled")) { [weak self] _ in
            guard let window = self?.view.window else { return }
            window.overrideUserInterfaceStyle = window.traitCollection.userInterfaceStyle == .dark ? .light : .dark
        })
        appearance.accessibilityLabel = "Light or dark"
        navigationItem.rightBarButtonItem = appearance

        monitor.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(monitor)
        let width = monitor.widthAnchor.constraint(equalToConstant: 360)
        width.priority = .defaultHigh   // shrinks on narrow (iPhone) screens
        NSLayoutConstraint.activate([
            width,
            monitor.leadingAnchor.constraint(greaterThanOrEqualTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 8),
            monitor.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -12),
            monitor.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 12),
            monitor.bottomAnchor.constraint(lessThanOrEqualTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -12),
        ])
        if traitCollection.horizontalSizeClass == .compact { monitor.setCollapsed(true) }
        LabActions.openMarkdownFile = { [weak self] done in self?.presentMarkdownPicker(done) }
        LabActions.openScreen = { [weak self] in self?.show($0) }
        monitor.onRecreate = { [weak self] in
            guard let self, let s = self.current else { return }
            self.current = nil
            self.show(s)
        }

        timer = Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                if ProcessInfo.processInfo.environment["MC_NOPANEL"] == nil {
                    self.monitor.refresh(idle: self.composeView?.isIdle ?? true)
                } else {
                    self.monitor.isHidden = true
                }
                self.logStatsIfStress()
            }
        }
    }

    deinit { timer?.invalidate(); tapTimer?.invalidate(); resizeTimer?.invalidate() }

    /// MC_RESIZE=1: sweeps the window width every 30 ms (Mac Catalyst) and logs how many size changes
    /// got a frame presented in the same transaction.
    private var resizeTimer: Timer?
    private var resizeSteps = 0
    private func startResizeSweep() {
        #if targetEnvironment(macCatalyst)
        guard ProcessInfo.processInfo.environment["MC_RESIZE"] != nil, resizeTimer == nil else { return }
        resizeTimer = Timer.scheduledTimer(withTimeInterval: 0.03, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, let scene = self.view.window?.windowScene else { return }
                self.resizeSteps += 1
                let phase = Double(self.resizeSteps) * 0.08
                let width = 900 + 300 * sin(phase)
                let height = 700 + 120 * cos(phase * 0.7)
                let origin = scene.effectiveGeometry.systemFrame.origin
                scene.requestGeometryUpdate(.Mac(systemFrame: CGRect(origin: origin, size: CGSize(width: width, height: height))))
                if self.resizeSteps % 60 == 0, let cv = self.composeView {
                    FileHandle.standardError.write("resize: steps \(self.resizeSteps) synchronousFrames \(cv.resizeFramesPresented) size \(Int(cv.bounds.width))x\(Int(cv.bounds.height))\n".data(using: .utf8)!)
                }
            }
        }
        #endif
    }

    private var lastLog = CACurrentMediaTime(), longestWait = 0.0
    private func logStatsIfStress() {
        guard stressEnabled || ProcessInfo.processInfo.environment["MC_STATS"] != nil, CACurrentMediaTime() - lastLog > 2 else { return }
        let since = lastLog
        lastLog = CACurrentMediaTime()
        let st = monitor.stats
        let drawn = st.samples.filter { $0.info.presented && $0.time > since }
        func avg(_ f: (FrameInfo) -> Double) -> Double {
            drawn.isEmpty ? 0 : drawn.map { f($0.info) * 1000 }.reduce(0, +) / Double(drawn.count)
        }
        let line = String(format: "frames: fps %d  hz %d  cpu avg %.2f p95 %.2f max %.2f  [anim %.2f recomp %.2f layout %.2f draw %.2f]  gpu %.2f  dropped %d  missedVsyncs %d  drawCalls %d  glassPasses %d\n",
                          st.fps, st.displayHz ?? 0, st.cpu?.avg ?? 0, st.cpu?.p95 ?? 0, st.cpu?.max ?? 0,
                          avg(\.animation), avg(\.recompose), avg(\.layout), avg(\.draw), st.gpuMs ?? 0, st.totalDropped, st.missedVsyncs, drawn.last?.info.drawCalls ?? 0, composeView?.lastGlassPasses ?? 0)
        FileHandle.standardError.write(line.data(using: .utf8)!)
        if let r = composeView?.takePresentReport() {
            FileHandle.standardError.write(String(format: "shown: frames %d  gaps %d  latency %.1f worst %.1f ms  longest wait for a drawable %.1f ms\n",
                                                  r.shown, r.gaps, r.latency, r.worst, longestWait).data(using: .utf8)!)
            longestWait = 0
        }
        for smp in st.samples where smp.info.cpuTotal > 0.008 && smp.time > since {
            let i = smp.info
            FileHandle.standardError.write(String(format: "  spike %.1f ms: anim %.1f recomp %.1f layout %.1f draw %.1f (record %.1f encode %.1f; glyphs %d in %.1f ms; offscreen %d, new textures %d; layers %d)\n",
                i.cpuTotal * 1000, i.animation * 1000, i.recompose * 1000, i.layout * 1000, i.draw * 1000,
                i.record, i.encode, i.glyphs, i.glyphMs, i.offscreenLayers, i.offscreenAllocs, i.recordedLayers).data(using: .utf8)!)
        }
    }

    /// MC_STRESS: random clicks every 40 ms on top of the scroll fuzzing (buttons, row toggles).
    private var tapTimer: Timer?
    private var taps = 0
    private func startTapFuzz() {
        guard stressEnabled, tapTimer == nil else { return }
        tapTimer = Timer.scheduledTimer(withTimeInterval: 0.04, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, let cv = self.composeView, cv.bounds.width > 0 else { return }
                let p = CGPoint(x: .random(in: 0..<cv.bounds.width), y: .random(in: 0..<cv.bounds.height))
                cv.performClick(at: p)
                self.taps += 1
                if self.taps % 250 == 0 {
                    FileHandle.standardError.write("taps: \(self.taps)\n".data(using: .utf8)!)
                }
            }
        }
    }

    private var nativeView: UIView?

    /// Screens that bring their own Compose NavigationStack bars (the Cupertino catalog) hide UIKit's bar
    /// where the list sits beside them; collapsed (iPhone) the bar stays for the way back to the list.
    func updateNavigationBar() {
        let collapsed = splitViewController?.isCollapsed != false
        let own = current == .cupertino || current == .bars || (current == .compare && !collapsed)
        navigationController?.setNavigationBarHidden(own, animated: false)
        // Without its bar UIKit drops the swipe back to the list; keep it, but only when no Compose page wants it.
        navigationController?.interactivePopGestureRecognizer?.delegate = self
        if #available(iOS 26, *) { navigationController?.interactiveContentPopGestureRecognizer?.delegate = self }
        LabActions.back = own && collapsed && view.window != nil ? { [weak self] in
            // Collapsed, the split view keeps this controller's navigation controller inside the list's.
            guard let nav = self?.navigationController else { return }
            (nav.viewControllers.count > 1 ? nav : nav.navigationController ?? nav).popViewController(animated: true)
        } : nil
    }

    func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool {
        guard composeView?.backDispatcher.canGoBack != true, let nav = navigationController else { return false }
        return nav.viewControllers.count > 1 || (nav.navigationController?.viewControllers.count ?? 0) > 1
    }

    override func viewWillLayoutSubviews() {
        super.viewWillLayoutSubviews()
        updateNavigationBar()
    }

    func show(_ screen: LabScreen) {
        loadViewIfNeeded()
        guard screen != current else { return }
        current = screen
        composeView?.removeFromSuperview()   // deinit disposes the composition
        composeView = nil
        nativeView?.removeFromSuperview()
        nativeView = nil
        Recompositions.reset(); RecomposedScopes.reset()
        monitor.stats.reset()

        if screen == .scrollmatch, ProcessInfo.processInfo.environment["MC_NATIVE"] != nil {
            let nv = NativeScrollMatchView(frame: .zero)
            nv.translatesAutoresizingMaskIntoConstraints = false
            view.insertSubview(nv, belowSubview: monitor)
            NSLayoutConstraint.activate([
                nv.leadingAnchor.constraint(equalTo: view.leadingAnchor),
                nv.trailingAnchor.constraint(equalTo: view.trailingAnchor),
                nv.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
                nv.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            ])
            nativeView = nv
            title = screen.title
            return
        }
        let content = screen.content, player = videoPlayer, isVideo = screen == .video
        guard let cv = ComposeView(content: {
            CompositionLocalProvider(LocalVideoPlayer.provides(player)) {
                Box(Modifier.fillMaxSize()) {
                    content()
                    MiniPlayerHost(isVideoScreen: isVideo)
                }
            }
        }) else { return }
        let env = ProcessInfo.processInfo.environment
        let stats = monitor.stats
        LagLog.shared.open("\(screen)")
        cv.onFrame = { RecomposedScopes.record($0.recomposedScopes); stats.record(FrameInfo($0)); LagLog.shared.record($0) }
        if env["MC_STATS"] != nil {
            let record = cv.onFrame
            let ticks = env["MC_TICKS"] != nil
            var last = 0.0, line = ""
            cv.onFrame = { [weak self, weak cv] in
                record?($0)
                if ticks, let cv {
                    // One letter per tick: . fine, a digit = extra vsyncs the tick came late, w waited for a drawable, s slow, b left out.
                    let late = last > 0 && !$0.resumedFromIdle ? Int((($0.timestamp - last) / max($0.targetInterval, 0.001)).rounded()) - 1 : 0
                    last = $0.timestamp
                    line += late > 0 ? "\(min(9, late))" : ""
                    line += $0.gpuBlocked ? "b" : cv.lastDrawableWaitMs > 5 && $0.presented ? "w" : $0.recordMs + $0.encodeMs + $0.layoutMs + $0.frameClockMs + $0.recomposeMs > 12 ? "s" : $0.presented ? "." : "_"
                    if line.count >= 100 { FileHandle.standardError.write("ticks: \(line)\n".data(using: .utf8)!); line = "" }
                }
                if let self, let cv { self.longestWait = max(self.longestWait, cv.lastDrawableWaitMs) }
            }
        }
        cv.translatesAutoresizingMaskIntoConstraints = false
        let ownBars = screen == .cupertino || screen == .bars
        view.insertSubview(cv, belowSubview: monitor)
        NSLayoutConstraint.activate([
            // Screens with their own bars reach under the sidebar and the status bar; the others stay clear of both.
            cv.leadingAnchor.constraint(equalTo: ownBars ? view.leadingAnchor : view.safeAreaLayoutGuide.leadingAnchor),
            cv.trailingAnchor.constraint(equalTo: ownBars ? view.trailingAnchor : view.safeAreaLayoutGuide.trailingAnchor),
            cv.topAnchor.constraint(equalTo: ownBars ? view.topAnchor : view.safeAreaLayoutGuide.topAnchor),
            cv.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
        composeView = cv
        title = screen.title
        if screen == .videogrid { VideoScrollBench.startIfAsked(self, cv) }
        updateNavigationBar()
        // MC_RECOMP=1: live recomposition counts (ui-tooling RecompositionOverlay).
        if env["MC_RECOMP"] != nil { RecompositionOverlay.install(on: view) }
        // MC_INSPECT=<file>: write the layout inspector JSON 2 s after the screen opens.
        if let path = env["MC_INSPECT"] {
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak cv] in
                guard let cv else { return }
                try? cv.inspectorJSON().write(toFile: path, atomically: true, encoding: .utf8)
                NSLog("MCINSPECT wrote %@", path)
            }
        }
        // MC_SNAP=<png>: save a Metal capture of the screen 2 s after it opens (optional MC_SNAP_Y scrolls first).
        if let path = env["MC_SNAP"] {
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak cv] in
                guard let cv, let img = cv.captureImage(), let data = UIImage(cgImage: img).pngData() else { return }
                try? data.write(to: URL(fileURLWithPath: path))
                NSLog("MCSNAP wrote %@", path)
            }
        }
        startTapFuzz()
        startResizeSweep()
        scheduleScriptedClicks()
        // MC_DRAG="x1,y1,x2,y2[,seconds]" in screenshot pixels: a synthetic touch drag after 2 s.
        if let spec = ProcessInfo.processInfo.environment["MC_DRAG"] {
            let v = spec.split(separator: ",").compactMap { Double($0) }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in
                guard v.count >= 4, let cv = self?.composeView, let win = cv.window else { return }
                let s = win.screen.scale
                cv.performDrag(from: cv.convert(CGPoint(x: v[0] / s, y: v[1] / s), from: nil),
                               to: cv.convert(CGPoint(x: v[2] / s, y: v[3] / s), from: nil), duration: v.count > 4 ? v[4] : 0.25)
            }
        }
        // MC_A11Y=<seconds>: dump the accessibility tree (container types, labels) to stderr after that delay.
        if let t = ProcessInfo.processInfo.environment["MC_A11Y"].flatMap(Double.init) {
            DispatchQueue.main.asyncAfter(deadline: .now() + t) { [weak self] in
                func dump(_ e: Any, _ depth: Int) {
                    guard depth < 6, let o = e as? NSObject else { return }
                    let type = o.accessibilityContainerType == .list ? " [list]" : (o.accessibilityContainerType == .semanticGroup ? " [group]" : "")
                    let label = o.isAccessibilityElement ? " \"\(o.accessibilityLabel ?? "")\"" : ""
                    if !type.isEmpty || !label.isEmpty {
                        FileHandle.standardError.write("a11y: \(String(repeating: "  ", count: depth))\(Swift.type(of: o))\(type)\(label)\n".data(using: .utf8)!)
                    }
                    for c in (o.accessibilityElements ?? []).prefix(40) { dump(c, depth + 1) }
                }
                if let cv = self?.composeView { dump(cv, 0) }
            }
        }
        // MC_CTXMENU="x,y" (screenshot px): print the context menu a long-press there would show, after 2.5 s.
        if let spec = ProcessInfo.processInfo.environment["MC_CTXMENU"] {
            let v = spec.split(separator: ",").compactMap { Double($0) }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { [weak self] in
                guard v.count == 2, let cv = self?.composeView, let win = cv.window else { return }
                let p = cv.convert(CGPoint(x: v[0] / win.screen.scale, y: v[1] / win.screen.scale), from: nil)
                FileHandle.standardError.write("ctxmenu: \(cv.describeContextMenu(at: p))\n".data(using: .utf8)!)
            }
        }
        // MC_SCRUB=<points>: 2.2 s after launch, drag the showing scroll indicator's thumb (use with MC_PULL to show it).
        if let d = ProcessInfo.processInfo.environment["MC_SCRUB"].flatMap(Double.init) {
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) { [weak self] in
                let at = self?.composeView?.performIndicatorScrub(by: CGFloat(d))
                FileHandle.standardError.write("scrub: thumb at \(at.map { "\($0)" } ?? "none")\n".data(using: .utf8)!)
            }
        }
        // MC_TOP=<seconds>: status-bar tap (scrollsToTop) after that delay.
        if let t = ProcessInfo.processInfo.environment["MC_TOP"].flatMap(Double.init) {
            DispatchQueue.main.asyncAfter(deadline: .now() + t) { [weak self] in self?.composeView?.performStatusBarTap() }
        }
        // MC_SWEEP=<points per second>: flings the page down and up for ever, to measure scrolling.
        if let speed = env["MC_SWEEP"].flatMap(Double.init) {
            var down = true
            Timer.scheduledTimer(withTimeInterval: 1.4, repeats: true) { [weak cv] t in
                MainActor.assumeIsolated {
                    guard let cv else { t.invalidate(); return }
                    cv.performScrollDrag(at: CGPoint(x: cv.bounds.midX, y: cv.bounds.midY), delta: down ? -40 : 40, vertical: true,
                                         releaseVelocity: down ? -speed : speed)
                    down.toggle()
                }
            }
        }
        // MC_PULL=<points>[,<release velocity>[,x,y(screenshot px)[,h]]]: drag the scroll chain after 2 s
        // (default at the screen centre, vertical; "h" scrolls horizontally).
        if let spec = ProcessInfo.processInfo.environment["MC_PULL"] {
            let parts = spec.split(separator: ",")
            let v = parts.compactMap { Double($0) }
            let horizontal = parts.last == "h"
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in
                guard let cv = self?.composeView, let d = v.first else { return }
                var at = CGPoint(x: cv.bounds.midX, y: cv.bounds.midY)
                if v.count >= 4, let win = cv.window {
                    at = cv.convert(CGPoint(x: v[2] / win.screen.scale, y: v[3] / win.screen.scale), from: nil)
                }
                cv.performScrollDrag(at: at, delta: d, vertical: !horizontal,
                                     releaseVelocity: v.count > 1 ? v[1] : nil)
            }
        }
    }

    /// MC_CLICKS="x,y;x,y…": screenshot-pixel coordinates (screen scale) clicked 0.6 s apart after 2 s,
    /// through the same pointer path as touches (UI smoke tests from the command line).
    private func scheduleScriptedClicks() {
        guard let spec = ProcessInfo.processInfo.environment["MC_CLICKS"] else { return }
        let pts = spec.split(separator: ";").compactMap { pair -> CGPoint? in
            let v = pair.split(separator: ",").compactMap { Double($0) }
            return v.count == 2 ? CGPoint(x: v[0], y: v[1]) : nil
        }
        let hold = ProcessInfo.processInfo.environment["MC_CLICK_HOLD"].flatMap(Double.init) ?? 0.08
        for (i, px) in pts.enumerated() {
            DispatchQueue.main.asyncAfter(deadline: .now() + 2 + 0.6 * Double(i)) { [weak self] in
                guard let cv = self?.composeView, let win = cv.window else { return }
                let scale = win.screen.scale
                cv.performClick(at: cv.convert(CGPoint(x: px.x / scale, y: px.y / scale), from: nil), holdFor: hold)
            }
        }
    }
}
