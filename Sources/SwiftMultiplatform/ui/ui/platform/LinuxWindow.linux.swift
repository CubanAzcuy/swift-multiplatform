// SPDX-License-Identifier: Apache-2.0
// The Linux window, as ComposeWindow is in Compose for desktop: SDL opens it (ComposeWindow.h), LinuxInput takes what
// happens to it, and frames are drawn with Skia only when something changes.
#if os(Linux) && canImport(SwiftMultiplatformSkia)
import SwiftMultiplatformFoundation
import SwiftMultiplatformSkia
import Dispatch
import SwiftMultiplatformRuntime

@MainActor
final class LinuxWindow: WindowSystem {
    let window: OpaquePointer
    private(set) var view: ComposeView!
    private var input: LinuxInput!
    private var accessibility: LinuxAccessibility!
    private let surfaces: LinuxWindowSurfaces
    let state: WindowState
    private let player = sc_player_new()
    private var metrics = cw_metrics()
    private var needsFrame = true, needsShow = false, running = true
    private var lastFrame = 0.0
    private var applied: (placement: WindowPlacement, minimized: Bool, size: CGSize)
    /// What the desktop said last. Only a change of it is written to `state`: an answer from before a request of ours says nothing new.
    private var told: (placement: WindowPlacement, size: CGSize)
    private let savedState: String?
    private let environment: (log: Bool, shot: String?, quitAfter: Int)
    private var frames = 0
    private var fontFamily: String?
    private var dropped: (files: [String], text: String?, x: Float, y: Float) = ([], nil, 0, 0)

    /// nil when no window can be opened; `cw_error` says why.
    init?(title: String, appId: String, state: WindowState, savedState: String?, content: @escaping () -> Void) {
        func env(_ name: String) -> String? { getenv(name).map { String(cString: $0) } }
        guard let w = cw_create(title, appId, Int32(state.size.width), Int32(state.size.height), env("COMPOSE_SOFTWARE") == "1") else { return nil }
        window = w
        surfaces = LinuxWindowSurfaces(w)
        self.state = state
        self.savedState = savedState
        applied = (.Floating, false, state.size); told = (.Floating, state.size)
        environment = (env("COMPOSE_FRAME_LOG") == "1", env("COMPOSE_WINDOW_SHOT"), env("COMPOSE_QUIT_AFTER").flatMap { Int($0) } ?? 0)
        SkiaPlayer.connect()
        cw_get_metrics(w, &metrics)
        LinuxDesktop.shared.isDark = cw_is_dark()
        view = ComposeView(describe(), saved: savedState.map(SavedStateFile.read) ?? [], content: content)
        sc_player_window(player, Float(metrics.width), metrics.density)
        view.requestFrame = { [unowned self] in needsFrame = true }
        view.nativeSurfaces.system = surfaces
        input = LinuxInput(view: view, system: self)
        accessibility = LinuxAccessibility(view: view, title: title)
        view.moveLifecycle(3)
        LinuxDesktop.chooser = { [weak self] request, result in
            MainActor.assumeIsolated { if let self { self.choose(request, result) } else { result(nil) } }
        }
        readDesktop()
    }

    private func choose(_ request: LinuxFileRequest, _ result: @escaping ([String]?) -> Void) {
        let names = request.filters.map { strdup($0.name) }, patterns = request.filters.map { strdup($0.pattern) }
        defer { (names + patterns).forEach { free($0) } }
        let namePointers = names.map { $0.map { UnsafePointer($0) } }, patternPointers = patterns.map { $0.map { UnsafePointer($0) } }
        let waiting = Unmanaged.passRetained(FileResult(result)).toOpaque()
        cw_choose_files(window, request.kind.rawValue, request.multiple, namePointers, patternPointers, Int32(names.count),
                        request.location, filesChosen, waiting)
    }

    /// The portal is asked off the main thread. It is asked again when the window gets the focus, after a visit to the settings.
    private func readDesktop() {
        let kind = LinuxDesktop.shared.kind
        DispatchQueue.global().async { [weak self] in
            let settings = LinuxDesktop.read(kind)
            DispatchQueue.main.async { MainActor.assumeIsolated { if LinuxDesktop.shared.apply(settings) { self?.textChanged() } } }
        }
    }
    private func textChanged() {
        if fontFamily != LinuxDesktop.shared.fontFamily {
            fontFamily = LinuxDesktop.shared.fontFamily
            sc_font_default(fontFamily ?? "")
            view.remeasureText()
        }
        update()
    }

    // WindowSystem
    func describe() -> AndroidWindow {
        var w = AndroidWindow(width: CGFloat(metrics.width) / CGFloat(metrics.density), height: CGFloat(metrics.height) / CGFloat(metrics.density),
                              density: CGFloat(metrics.density), fontScale: CGFloat(LinuxDesktop.shared.fontScale))
        w.isNight = LinuxDesktop.shared.isDark
        w.isFocused = input?.focused ?? true
        w.dialogWidth = 560
        return w
    }
    func setCursor(_ icon: Int32) { cw_set_cursor(icon) }
    func textInput(_ on: Bool) { cw_text_input(window, on) }
    func resetComposition() { cw_text_reset(window) }
    func textArea(_ caret: CGRect) { cw_text_area(window, Int32(caret.minX), Int32(caret.minY), Int32(caret.width), Int32(caret.height)) }
    func clipboard(primary: Bool) -> String? {
        guard let text = cw_clipboard_get(primary) else { return nil }
        defer { cw_free(text) }
        return String(cString: text)
    }
    func setClipboard(_ text: String, primary: Bool) { cw_clipboard_set(primary, text) }
    func dragPicture(_ image: Int32?) { sc_player_drag(player, image ?? 0); needsShow = true }
    func moveDragPicture(x: Float, y: Float) { sc_player_drag_at(player, x, y); needsShow = true }
    func openUri(_ uri: String) -> Bool { cw_open_url(uri) }

    func run() {
        cw_watch(mainQueueDescriptor())
        // What was posted before the watching began, while the content was first composed, runs now: the descriptor
        // only says something when the queue gets its first block.
        drainMainQueue(nil)
        var event = cw_event()
        while running {
            // Nothing to draw: sleep until something happens. Otherwise until the next frame is due.
            let period = 1000 / Double(metrics.refresh)
            var due = drawing ? max(0, lastFrame + period - 1.5 - CACurrentMediaTime() * 1000) : -1
            if let told = accessibility.wait(CACurrentMediaTime() * 1000) { due = due < 0 ? told : min(due, told) }
            if cw_wait(window, &event, Int32(due.rounded(.up))) {
                // Blocks that post blocks would keep the queue's wakes coming: a frame that is due is drawn between them.
                repeat { handle(event) } while !(Int(event.type) == CW_WAKE && frameDue) && cw_wait(window, &event, 0)
            }
            apply()
            if frameDue { frame(CACurrentMediaTime() * 1000) }
            accessibility.update(CACurrentMediaTime() * 1000)
        }
        close()
    }
    private var drawing: Bool { (needsFrame || needsShow) && !input.hidden && !input.minimized }
    private var frameDue: Bool { drawing && CACurrentMediaTime() * 1000 >= lastFrame + 1000 / Double(metrics.refresh) - 2 }

    private func frame(_ now: Double) {
        lastFrame = now
        var changed = needsShow
        needsShow = false
        let start = Int64(CACurrentMediaTime() * 1e9)
        if needsFrame {
            needsFrame = false
            if let words = view.frame(nanos: start) { sc_play(player, words, Int32(words.count)); changed = true }
            // The caret may have moved, by typing or by scrolling; it is known once the text is laid out.
            input.placeInput()
        }
        // Native surfaces follow the layout; where they go shows with the window's next picture.
        cw_surface_dispatch(&surfaces.native)
        let points = CGSize(width: CGFloat(metrics.width) / CGFloat(metrics.density), height: CGFloat(metrics.height) / CGFloat(metrics.density))
        if view.nativeSurfaces.sync(view, window: points, density: Double(metrics.density)) { changed = true }
        guard changed else { view.nativeSurfaces.reap(); return }
        let composed = CACurrentMediaTime() * 1000
        frames += 1
        var times = cw_times()
        let watched = view.onFrame != nil
        _ = withUnsafeMutablePointer(to: &times) { cw_draw(window, player, LinuxDesktop.shared.isDark ? 0xFF000000 : 0xFFFFFFFF, environment.shot, watched ? $0 : nil) }
        if watched {
            view.windowFrameShown(start: start, end: Int64(CACurrentMediaTime() * 1e9), waited: times.wait_ns, gpu: times.gpu_ns, refresh: metrics.refresh)
        }
        view.nativeSurfaces.reap()
        input.updateCursor()
        if environment.log {
            let end = CACurrentMediaTime() * 1000
            func ms(_ v: Double) -> Double { (v * 10).rounded() / 10 }
            print("frame \(frames): compose \(ms(composed - now)) ms, draw \(ms(end - composed)) ms")
            fflush(stdout)
        }
        if environment.quitAfter > 0, frames >= environment.quitAfter { running = false }
    }

    /// The size, the density or a setting of the desktop changed.
    private func update() {
        cw_get_metrics(window, &metrics)
        sc_player_window(player, Float(metrics.width), metrics.density)
        follow()
        view.update(describe())
        needsShow = true
    }

    /// What the user did to the window, by its title bar or its edges, into `state`.
    private func follow() {
        let placement: WindowPlacement = metrics.placement == 2 ? .Fullscreen : metrics.placement == 1 ? .Maximized : .Floating
        if placement != told.placement { told.placement = placement; applied.placement = placement; state.placement = placement }
        // Compose's size is the floating window's; the others go by the screen.
        let size = CGSize(width: (CGFloat(metrics.width) / CGFloat(metrics.density)).rounded(), height: (CGFloat(metrics.height) / CGFloat(metrics.density)).rounded())
        if placement == .Floating, size != told.size { told.size = size; applied.size = size; state.size = size }
    }

    private func handle(_ e: cw_event) {
        let text = e.text.map { String(cString: $0) } ?? ""
        // With COMPOSE_FRAME_LOG: what the input method really sends, for finding faults that only a desktop shows.
        if environment.log, Int(e.type) == CW_TEXT || Int(e.type) == CW_EDITING {
            print("\(Int(e.type) == CW_TEXT ? "text" : "editing") \"\(text)\""); fflush(stdout)
        }
        switch Int(e.type) {
        case CW_CLOSE: running = false
        case CW_WAKE:
            drainMainQueue(nil); cw_watch_done()
            if accessibility.handleRequests() { needsFrame = true }
        case CW_METRICS: update()
        // Exposed is also how a window that was covered, or behind a blanked screen, comes back: no "shown" follows.
        case CW_EXPOSED: input.handle(.hidden(false)); needsShow = true
        case CW_SHOWN, CW_RESTORED:
            input.handle(.hidden(false)); input.handle(.minimized(false))
            state.isMinimized = false; applied.minimized = false
            update()
        case CW_HIDDEN: input.handle(.hidden(true)); save()
        case CW_MINIMIZED: input.handle(.minimized(true)); state.isMinimized = true; applied.minimized = true; save()
        case CW_FOCUS: input.handle(.focus(true)); accessibility.focus(true); readDesktop()
        case CW_BLUR: input.handle(.focus(false)); accessibility.focus(false); save()
        case CW_THEME: LinuxDesktop.shared.isDark = cw_is_dark(); update(); readDesktop()
        case CW_MOTION: input.handle(.move(x: e.x, y: e.y, buttons: Int(e.code), meta: e.mods, time: e.time))
        case CW_LEAVE: input.handle(.leave)
        case CW_DOWN, CW_UP: input.handle(.button(down: Int(e.type) == CW_DOWN, x: e.x, y: e.y, buttons: Int(e.code), meta: e.mods, time: e.time))
        case CW_WHEEL:
            input.handle(.wheel(x: Float(e.id >> 32), y: Float(Int32(truncatingIfNeeded: e.id)), notchesX: CGFloat(e.x), notchesY: CGFloat(e.y), meta: e.mods))
        case CW_FINGER_DOWN, CW_FINGER_MOVE, CW_FINGER_UP, CW_FINGER_CANCEL:
            let action: AndroidTouch = Int(e.type) == CW_FINGER_DOWN ? .down : Int(e.type) == CW_FINGER_MOVE ? .move : Int(e.type) == CW_FINGER_UP ? .up : .cancel
            input.handle(.finger(action, id: e.id, x: e.x, y: e.y, pressure: e.pressure, time: e.time))
        case CW_KEY_DOWN, CW_KEY_UP: input.handle(.key(down: Int(e.type) == CW_KEY_DOWN, code: e.code, meta: e.mods, unicode: e.unicode))
        case CW_TEXT: input.handle(.text(text))
        case CW_EDITING: input.handle(.editing(text, cursor: Int(e.code)))
        case CW_DROP_FILE: dropped.files.append(text); (dropped.x, dropped.y) = (e.x, e.y)
        case CW_DROP_TEXT: dropped.text = (dropped.text.map { $0 + "\n" } ?? "") + text; (dropped.x, dropped.y) = (e.x, e.y)
        case CW_DROP_END:
            let d = dropped
            dropped = ([], nil, 0, 0)
            if !d.files.isEmpty || d.text != nil { input.handle(.dropped(files: d.files, text: d.text, x: d.x, y: d.y)) }
        default: break
        }
    }

    /// What the UI changed in `state`.
    private func apply() {
        if state.placement != applied.placement {
            let was = applied.placement
            applied.placement = state.placement
            if was == .Fullscreen { cw_set_fullscreen(window, false) }
            switch state.placement {
            case .Fullscreen: cw_set_fullscreen(window, true)
            case .Maximized: cw_set_maximized(window, true)
            case .Floating: if was == .Maximized { cw_set_maximized(window, false) }
            }
        }
        if state.isMinimized != applied.minimized { applied.minimized = state.isMinimized; cw_set_minimized(window, state.isMinimized) }
        if state.size != applied.size { applied.size = state.size; cw_resize(window, Int32(state.size.width), Int32(state.size.height)) }
    }

    private func save() { if let savedState { SavedStateFile.write(view.save(), to: savedState) } }

    private func close() {
        save()
        accessibility.close()
        view.dispose()
        view.nativeSurfaces.reap()
        sc_player_free(player)
        cw_destroy(window)
    }
}

/// Who waits for a file dialog's answer.
private final class FileResult: @unchecked Sendable {
    let call: ([String]?) -> Void
    init(_ call: @escaping ([String]?) -> Void) { self.call = call }
}

/// The dialog's answer, maybe on a thread of its own: the paths are copied and handed on on the main one.
private func filesChosen(_ user: UnsafeMutableRawPointer?, _ files: UnsafePointer<UnsafePointer<CChar>?>?, _ count: Int32) {
    guard let user else { return }
    let waiting = Unmanaged<FileResult>.fromOpaque(user).takeRetainedValue()
    let paths: [String]? = count < 0 ? nil : (0..<Int(count)).compactMap { i in files?[i].map { String(cString: $0) } }
    DispatchQueue.main.async { waiting.call(paths) }
}

/// The window's native surfaces, by number.
private final class LinuxWindowSurfaces: NativeSurfaceSystem {
    private let window: OpaquePointer
    var native = cw_native()
    private var made: [Int: OpaquePointer] = [:], last = 0

    init(_ window: OpaquePointer) {
        self.window = window
        cw_native_window(window, &native)
    }
    var surfaceWindow: (kind: LinuxSurfaceKind, display: UnsafeMutableRawPointer?, unit: Double)? {
        guard Int(native.kind) != CW_NATIVE_NONE else { return nil }
        var metrics = cw_metrics()
        cw_get_metrics(window, &metrics)
        return (Int(native.kind) == CW_NATIVE_WAYLAND ? .wayland : .x11, native.display, Double(metrics.pixel))
    }
    func makeSurface(existing: UInt) -> (id: Int, window: UInt, scales: Bool)? {
        guard let s = cw_surface_create(&native, existing) else { return nil }
        last += 1
        made[last] = s
        return (last, UInt(cw_surface_handle(s)), cw_surface_scales(s))
    }
    func placeSurface(_ id: Int, _ g: SurfaceGeometry) {
        guard let s = made[id] else { return }
        let shape = g.shape.flatMap { [$0.x, $0.y, $0.width, $0.height] }
        cw_surface_place(s, g.place.x, g.place.y, g.place.width, g.place.height, shape, Int32(g.shape.count))
    }
    func hideSurface(_ id: Int) { if let s = made[id] { cw_surface_hide(s) } }
    func stackSurfaces(_ ids: [Int]) {
        let list: [OpaquePointer?] = ids.compactMap { made[$0] }
        list.withUnsafeBufferPointer { cw_surface_stack($0.baseAddress, Int32($0.count)) }
    }
    func destroySurface(_ id: Int) { if let s = made.removeValue(forKey: id) { cw_surface_destroy(s) } }
}

/// libdispatch's descriptor for the main queue, and its own way to run what waits there.
@_silgen_name("_dispatch_get_main_queue_port_4CF") private func mainQueueDescriptor() -> Int32
@_silgen_name("_dispatch_main_queue_callback_4CF") private func drainMainQueue(_ msg: UnsafeMutableRawPointer?)
#endif
