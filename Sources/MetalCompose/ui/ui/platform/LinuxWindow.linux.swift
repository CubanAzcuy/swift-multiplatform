// SPDX-License-Identifier: Apache-2.0
// The Linux window: what ComposeView.android.kt does on Android, and ComposeWindow and ComposeSceneMediator do in Compose
// for desktop. SDL's events become the same calls Android's activity makes on the ComposeView (ComposeWindow.h).
#if os(Linux) && canImport(ComposeSkia)
import ComposeFoundation
import ComposeSkia
import MetalComposeRuntime

@MainActor
final class LinuxWindow {
    let window: OpaquePointer
    let view: ComposeView
    let state: WindowState
    private let player = sc_player_new()
    private var metrics = cw_metrics()
    private var needsFrame = true, needsShow = false, running = true
    private var lastFrame = 0.0
    private var focused = true, hidden = false, minimized = false
    private var pointer: (x: Float, y: Float) = (0, 0), pressed = 0
    private var fingers: [AndroidFinger] = []
    private var textInput = false
    private var applied: (placement: WindowPlacement, minimized: Bool, size: CGSize)
    private let savedState: String?
    private var frameTimes: [Double] = []
    private let environment: (log: Bool, shot: String?, quitAfter: Int)
    private var frames = 0

    /// nil when no window can be opened; `cw_error` says why.
    init?(title: String, appId: String, state: WindowState, savedState: String?, content: @escaping () -> Void) {
        func env(_ name: String) -> String? { getenv(name).map { String(cString: $0) } }
        guard let w = cw_create(title, appId, Int32(state.size.width), Int32(state.size.height), env("COMPOSE_SOFTWARE") == "1") else { return nil }
        window = w
        self.state = state
        self.savedState = savedState
        applied = (.Floating, false, state.size)
        environment = (env("COMPOSE_FRAME_LOG") == "1", env("COMPOSE_WINDOW_SHOT"), env("COMPOSE_QUIT_AFTER").flatMap { Int($0) } ?? 0)
        SkiaPlayer.connect()
        cw_get_metrics(w, &metrics)
        LinuxDesktop.shared.isDark = cw_is_dark()
        let saved = savedState.flatMap(LinuxWindow.read) ?? []
        view = ComposeView(LinuxWindow.describe(metrics, focused: true), saved: saved, content: content)
        sc_player_window(player, Float(metrics.width), metrics.density)
        connect()
        view.moveLifecycle(3)
    }

    private static func describe(_ m: cw_metrics, focused: Bool) -> AndroidWindow {
        var w = AndroidWindow(width: CGFloat(m.width) / CGFloat(m.density), height: CGFloat(m.height) / CGFloat(m.density),
                              density: CGFloat(m.density), fontScale: CGFloat(LinuxDesktop.shared.fontScale))
        w.isNight = LinuxDesktop.shared.isDark
        w.isFocused = focused
        w.dialogWidth = 560
        return w
    }

    private func connect() {
        view.requestFrame = { [unowned self] in needsFrame = true }
        view.clipboard = { set in
            if let set { cw_clipboard_set(false, set); return nil }
            guard let text = cw_clipboard_get(false) else { return nil }
            defer { cw_free(text) }
            return String(cString: text)
        }
        view.openUri = { cw_open_url($0) }
        view.callIme = { [unowned self] what, _, _, _, _ in
            switch ImeCall(rawValue: what) {
            case .start?, .showKeyboard?, .restart?: textInput = true; cw_text_input(window, true); placeInput()
            case .stop?, .hideKeyboard?: textInput = false; cw_text_input(window, false)
            case .updateSelection?: placeInput()
            default: break
            }
        }
        hasPrecisionPointer.value = true
    }

    /// The input method shows its candidates beside the caret.
    private func placeInput() {
        guard textInput, let f = view.textField else { return }
        let r = f.cursorRect().offsetBy(dx: f.textOrigin.x, dy: f.textOrigin.y), d = CGFloat(metrics.density)
        cw_text_area(window, Int32(r.minX * d), Int32(r.minY * d), Int32(max(1, r.width * d)), Int32(r.height * d))
    }

    func run() {
        cw_watch(mainQueueDescriptor())
        var event = cw_event()
        while running {
            // Nothing to draw: sleep until something happens. Otherwise until the next frame is due.
            let drawing = (needsFrame || needsShow) && !hidden && !minimized
            let period = 1000 / Double(metrics.refresh)
            let due = drawing ? max(0, lastFrame + period - 1.5 - CACurrentMediaTime() * 1000) : -1
            if cw_wait(window, &event, Int32(due.rounded(.up))) {
                repeat {
                    handle(event)
                } while cw_wait(window, &event, 0)
            }
            apply()
            let now = CACurrentMediaTime() * 1000
            if (needsFrame || needsShow) && !hidden && !minimized && now >= lastFrame + period - 2 { frame(now) }
        }
        close()
    }

    private func frame(_ now: Double) {
        lastFrame = now
        _ = view.stepWheel(now: now)
        var changed = needsShow
        needsShow = false
        if needsFrame {
            needsFrame = false
            if let words = view.frame(nanos: Int64(CACurrentMediaTime() * 1e9)) { sc_play(player, words, Int32(words.count)); changed = true }
            if view.wheel != nil { needsFrame = true }
        }
        guard changed else { return }
        let composed = CACurrentMediaTime() * 1000
        frames += 1
        _ = cw_draw(window, player, LinuxDesktop.shared.isDark ? 0xFF000000 : 0xFFFFFFFF, environment.shot)
        cw_set_cursor(view.pointerIconCode(xPx: pointer.x, yPx: pointer.y))
        if environment.log {
            let end = CACurrentMediaTime() * 1000
            print("frame \(frames): compose \(String(format1: composed - now)) ms, draw \(String(format1: end - composed)) ms")
            fflush(stdout)
        }
        if environment.quitAfter > 0, frames >= environment.quitAfter { running = false }
    }

    private func update() {
        cw_get_metrics(window, &metrics)
        sc_player_window(player, Float(metrics.width), metrics.density)
        view.update(LinuxWindow.describe(metrics, focused: focused))
        needsShow = true
    }
    private func lifecycle() { view.moveLifecycle(minimized || hidden ? 1 : focused ? 3 : 2) }

    private func send(_ action: AndroidTouch, _ changed: Int64, _ list: [AndroidFinger], _ time: Int64, _ mods: Int32) {
        view.touchMeta = mods
        view.touch(action, changed: changed, list, uptimeMs: time)
    }
    private func mouseFinger() -> AndroidFinger { AndroidFinger(id: 0, x: pointer.x, y: pointer.y, pressure: 1, type: .mouse) }

    func handle(_ e: cw_event) {
        let now = CACurrentMediaTime() * 1000
        switch Int(e.type) {
        case CW_CLOSE: running = false
        case CW_WAKE: drainMainQueue(nil); cw_watch_done()
        case CW_METRICS: update()
        case CW_EXPOSED: needsShow = true
        case CW_SHOWN, CW_RESTORED: hidden = false; minimized = false; state.isMinimized = false; applied.minimized = false; lifecycle(); update()
        case CW_HIDDEN: hidden = true; lifecycle(); save()
        case CW_MINIMIZED: minimized = true; state.isMinimized = true; applied.minimized = true; lifecycle(); save()
        case CW_FOCUS: focused = true; lifecycle(); update()
        case CW_BLUR:
            focused = false
            if pressed != 0 { send(.cancel, 0, [mouseFinger()], e.time, 0); pressed = 0 }
            lifecycle(); update(); save()
        case CW_THEME: LinuxDesktop.shared.isDark = cw_is_dark(); update()
        case CW_MOTION:
            pointer = (e.x, e.y)
            view.mouseButtons = Int(e.code)
            if pressed != 0 { send(.move, 0, [mouseFinger()], e.time, e.mods) }
            else { _ = view.mouse(1, xPx: e.x, yPx: e.y, h: 0, v: 0, hf: 0, vf: 0) }
            cw_set_cursor(view.pointerIconCode(xPx: e.x, yPx: e.y))
        case CW_LEAVE: if pressed == 0 { _ = view.mouse(2, xPx: pointer.x, yPx: pointer.y, h: 0, v: 0, hf: 0, vf: 0) }
        case CW_DOWN:
            pointer = (e.x, e.y)
            view.wheel?.stop(); view.wheel = nil
            view.mouseButtons = Int(e.code)
            // A second button while one is held is a change of the buttons, not another touch.
            send(pressed == 0 ? .down : .move, 0, [mouseFinger()], e.time, e.mods)
            pressed = Int(e.code)
        case CW_UP:
            pointer = (e.x, e.y)
            view.mouseButtons = Int(e.code)
            guard pressed != 0 else { return }
            pressed = Int(e.code)
            send(pressed == 0 ? .up : .move, 0, [mouseFinger()], e.time, e.mods)
        case CW_WHEEL:
            let x = CGFloat(e.x), y = CGFloat(e.y)
            // A notched wheel says whole numbers; a touchpad or a free wheel doesn't.
            let precise = abs(x - x.rounded()) > 0.001 || abs(y - y.rounded()) > 0.001
            view.scrollWheel(xPx: Float(e.id >> 32), yPx: Float(Int32(truncatingIfNeeded: e.id)), notchesX: x, notchesY: y, precise: precise,
                             shift: e.mods & Int32(CW_SHIFT) != 0, now: now)
        case CW_FINGER_DOWN:
            fingers.append(AndroidFinger(id: e.id, x: e.x, y: e.y, pressure: e.pressure, type: .touch))
            view.mouseButtons = 0
            send(.down, e.id, fingers, e.time, 0)
        case CW_FINGER_MOVE, CW_FINGER_UP:
            guard let i = fingers.firstIndex(where: { $0.id == e.id }) else { return }
            fingers[i].x = e.x; fingers[i].y = e.y; fingers[i].pressure = e.pressure
            if Int(e.type) == CW_FINGER_MOVE { send(.move, e.id, fingers, e.time, 0) }
            else { send(.up, e.id, fingers, e.time, 0); fingers.remove(at: i) }
        case CW_FINGER_CANCEL:
            if !fingers.isEmpty { send(.cancel, 0, fingers, e.time, 0); fingers = [] }
        case CW_KEY_DOWN, CW_KEY_UP:
            let down = Int(e.type) == CW_KEY_DOWN
            // While text input is on, what a key types arrives as text.
            let shortcut = e.mods & Int32(CW_CTRL | CW_META) != 0
            let used = view.key(e.code, meta: e.mods, unicode: textInput && !shortcut ? 0 : e.unicode, down: down)
            // Compose for desktop: Escape is Back.
            if !used, !down, e.code == 111 { _ = view.goBack() }
        case CW_TEXT:
            guard let f = view.textField, let text = e.text else { return }
            f.commands.commitText(String(cString: text), 1)
            placeInput()
        case CW_EDITING:
            guard let f = view.textField, let text = e.text else { return }
            let composing = String(cString: text)
            f.commands.setComposingText(composing, 1)
            if composing.isEmpty { f.commands.finishComposingText() }
            placeInput()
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

    // What `rememberSaveable` has is kept over a restart, as Android keeps it for a stopped app.
    private func save() {
        guard let savedState else { return }
        let bytes = view.save()
        guard let file = fopen(savedState, "wb") else { return }
        bytes.withUnsafeBytes { _ = fwrite($0.baseAddress, 1, $0.count, file) }
        fclose(file)
    }
    private static func read(_ path: String) -> [UInt8]? {
        guard let file = fopen(path, "rb") else { return nil }
        defer { fclose(file) }
        var out: [UInt8] = [], buffer = [UInt8](repeating: 0, count: 4096)
        while true {
            let n = fread(&buffer, 1, buffer.count, file)
            if n <= 0 { return out }
            out += buffer[0..<n]
        }
    }

    private func close() {
        save()
        view.dispose()
        sc_player_free(player)
        cw_destroy(window)
    }
}

/// libdispatch's descriptor for the main queue, and its own way to run what waits there.
@_silgen_name("_dispatch_get_main_queue_port_4CF") private func mainQueueDescriptor() -> Int32
@_silgen_name("_dispatch_main_queue_callback_4CF") private func drainMainQueue(_ msg: UnsafeMutableRawPointer?)

private extension String {
    init(format1 v: Double) { self = "\((v * 10).rounded() / 10)" }
}
#endif
