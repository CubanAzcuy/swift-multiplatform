// SPDX-License-Identifier: Apache-2.0
// The window's events as the calls Android's activity makes on the ComposeView: ComposeView.android.kt's part, with the
// behaviour of Compose for desktop (ComposeSceneMediator.desktop.kt). No SDL here, so tests feed it events of their own.
#if os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

/// What happens to a window. Places are pixels, times milliseconds on CLOCK_MONOTONIC.
enum WindowEvent {
    /// The pointer moved; `buttons` is PointerButtons' bits and `meta` Android's meta state.
    case move(x: Float, y: Float, buttons: Int, meta: Int32, time: Int64)
    /// A button went down or up; `buttons` are those held after it.
    case button(down: Bool, x: Float, y: Float, buttons: Int, meta: Int32, time: Int64)
    /// The pointer left the window.
    case leave
    /// Notches, right and down positive; a touchpad and a free wheel give parts of one.
    case wheel(x: Float, y: Float, notchesX: CGFloat, notchesY: CGFloat, meta: Int32)
    case finger(AndroidTouch, id: Int64, x: Float, y: Float, pressure: Float, time: Int64)
    /// `code` is Android's key code, `unicode` what the key types.
    case key(down: Bool, code: Int32, meta: Int32, unicode: UInt32)
    /// Typed or chosen in the input method.
    case text(String)
    /// The input method's composing text.
    case editing(String)
    case focus(Bool), minimized(Bool), hidden(Bool)
}

/// What the input asks of the window.
@MainActor protocol WindowSystem: AnyObject {
    func setCursor(_ icon: Int32)
    func textInput(_ on: Bool)
    /// Where the caret is, pixels, for the input method's candidates.
    func textArea(_ caret: CGRect)
    func clipboard(primary: Bool) -> String?
    func setClipboard(_ text: String, primary: Bool)
    /// False when it could not be handed on.
    func openUri(_ uri: String) -> Bool
    /// Focus, size or settings changed: the view wants to hear the window again.
    func describe() -> AndroidWindow
}

@MainActor
final class LinuxInput {
    let view: ComposeView
    unowned let system: WindowSystem
    private(set) var focused = true, hidden = false, minimized = false
    private(set) var pointer: (x: Float, y: Float) = (0, 0)
    private var pressed = 0
    private var fingers: [AndroidFinger] = []
    private(set) var isTextInputOn = false

    init(view: ComposeView, system: WindowSystem) {
        self.view = view
        self.system = system
        view.clipboard = { [unowned system] set in
            if let set { system.setClipboard(set, primary: false); return nil }
            return system.clipboard(primary: false)
        }
        view.openUri = { [unowned system] in system.openUri($0) }
        view.callIme = { [unowned self] what, _, _, _, _ in
            switch ImeCall(rawValue: what) {
            case .start?, .showKeyboard?, .restart?: isTextInputOn = true; self.system.textInput(true); placeInput()
            case .stop?, .hideKeyboard?: isTextInputOn = false; self.system.textInput(false)
            case .updateSelection?: placeInput()
            default: break
            }
        }
        hasPrecisionPointer.value = true
        // A desktop begins in keyboard mode, as Compose's does: whatever can be clicked can be reached with Tab.
        InputModeManager.shared.set(.keyboard)
    }

    func placeInput() {
        guard isTextInputOn, let f = view.textField else { return }
        let r = f.shown(f.cursorRect().offsetBy(dx: f.textOrigin.x, dy: f.textOrigin.y)), d = view.scale
        system.textArea(CGRect(x: r.minX * d, y: r.minY * d, width: max(1, r.width * d), height: r.height * d))
    }

    func updateCursor() { system.setCursor(view.pointerIconCode(xPx: pointer.x, yPx: pointer.y)) }

    private func send(_ action: AndroidTouch, _ changed: Int64, _ list: [AndroidFinger], _ time: Int64, _ meta: Int32) {
        view.touchMeta = meta
        view.touch(action, changed: changed, list, uptimeMs: time)
    }
    private func mouseFinger() -> AndroidFinger { AndroidFinger(id: 0, x: pointer.x, y: pointer.y, pressure: 1, type: .mouse) }
    private func hover(_ over: Bool) { _ = view.mouse(over ? 1 : 2, xPx: pointer.x, yPx: pointer.y, h: 0, v: 0, hf: 0, vf: 0) }

    /// Minimised or hidden: created. Without the focus: started. Else resumed, as Compose for desktop.
    private func lifecycle() { view.moveLifecycle(minimized || hidden ? 1 : focused ? 3 : 2) }

    func handle(_ event: WindowEvent) {
        switch event {
        case let .move(x, y, buttons, meta, time):
            pointer = (x, y)
            view.mouseButtons = buttons
            if pressed != 0 { send(.move, 0, [mouseFinger()], time, meta) } else { hover(true) }
            updateCursor()
        case .leave:
            if pressed == 0 { hover(false) }
        case let .button(down, x, y, buttons, meta, time):
            pointer = (x, y)
            view.mouseButtons = buttons
            if down {
                InputModeManager.shared.set(.keyboard)
                view.stopWheel()
                // A second button while one is held is a change of the buttons, not another touch.
                send(pressed == 0 ? .down : .move, 0, [mouseFinger()], time, meta)
                pressed = buttons
            } else if pressed != 0 {
                let middle = pressed == 4 && buttons == 0
                pressed = buttons
                send(buttons == 0 ? .up : .move, 0, [mouseFinger()], time, meta)
                // As on a Linux desktop: what the mouse selects is the primary selection, and the middle button puts it in
                // where it clicks (the field has moved its caret there).
                if middle {
                    if let f = view.textField, f.editable, let t = system.clipboard(primary: true), !t.isEmpty { f.commands.commitText(t, 1); placeInput() }
                } else if buttons == 0, let t = view.primaryText, !t.isEmpty {
                    system.setClipboard(t, primary: true)
                }
            }
        case let .wheel(x, y, notchesX, notchesY, meta):
            // A notched wheel says whole numbers.
            let precise = abs(notchesX - notchesX.rounded()) > 0.001 || abs(notchesY - notchesY.rounded()) > 0.001
            view.scrollWheel(xPx: x, yPx: y, notchesX: notchesX, notchesY: notchesY, precise: precise, shift: meta & 1 != 0)
        case let .finger(action, id, x, y, pressure, time):
            let finger = AndroidFinger(id: id, x: x, y: y, pressure: pressure, type: .touch)
            view.mouseButtons = 0
            switch action {
            case .down:
                InputModeManager.shared.set(.touch)
                fingers.append(finger)
                send(.down, id, fingers, time, 0)
            case .cancel:
                if !fingers.isEmpty { send(.cancel, 0, fingers, time, 0); fingers = [] }
            case .move, .up:
                guard let i = fingers.firstIndex(where: { $0.id == id }) else { return }
                fingers[i] = finger
                send(action, id, fingers, time, 0)
                if action == .up { fingers.remove(at: i) }
            }
        case let .key(down, code, meta, unicode):
            InputModeManager.shared.set(.keyboard)
            // While text input is on, what a key types arrives as text.
            let shortcut = meta & (0x1000 | 0x10000) != 0
            let used = view.key(code, meta: meta, unicode: isTextInputOn && !shortcut ? 0 : unicode, down: down)
            // Compose for desktop: Escape is Back.
            if !used, !down, code == 111 { _ = view.goBack(from: .escapeKey) }
        // The input method also says "nothing is being composed" when the caret or the selection moved. Without a composition that
        // changes nothing: put in as text, it would replace what is selected, and selecting with the mouse deleted it.
        case let .text(text):
            if view.textField == nil { _ = connection()?.commitText(text, 1); return }      // an editor of the app's own
            guard let f = view.textField, !text.isEmpty || f.state.composition != nil else { return }
            f.commands.commitText(text, 1)
            placeInput()
        case let .editing(composing):
            if view.textField == nil {
                guard let c = connection() else { return }
                _ = c.setComposingText(composing, 1)
                if composing.isEmpty { _ = c.finishComposingText() }
                return
            }
            guard let f = view.textField, !composing.isEmpty || f.state.composition != nil else { return }
            f.commands.setComposingText(composing, 1)
            if composing.isEmpty { f.commands.finishComposingText() }
            placeInput()
        case let .focus(on):
            focused = on
            if !on, pressed != 0 { send(.cancel, 0, [mouseFinger()], Int64(CACurrentMediaTime() * 1000), 0); pressed = 0 }
            lifecycle(); view.update(system.describe())
        case let .minimized(on): minimized = on; lifecycle()
        case let .hidden(on): hidden = on; lifecycle()
        }
    }
    /// The connection of an `establishTextInputSession`, made when the first text comes, as Android's bridge does.
    private func connection() -> (any InputConnection)? {
        if view.inputConnection == nil { view.inputConnection = view.inputRequest?.createInputConnection(EditorInfo()) }
        return view.inputConnection
    }
}

extension ComposeView {
    /// What is selected now, for the primary selection. Never from a password.
    var primaryText: String? {
        if let f = selectionField {
            let s = f.state.selection
            return f.secure || s.collapsed ? nil : String(decoding: Array(f.state.text.utf16)[s.min..<s.max], as: UTF16.self)
        }
        return textSelection?.selectedText()
    }
    /// One frame's times, as Android's FrameMetrics says them: from its start until it was handed over, late when that
    /// took longer than the display's turn. Nanoseconds; `waited` is the showing of it, which waits for the display.
    func windowFrameShown(start: Int64, end: Int64, waited: Int64, gpu: Int64, refresh: Float) {
        let hz = refresh > 1 ? refresh : 60
        frameShown(vsync: start, total: max(0, end - start - waited), gpu: gpu, deadline: Int64(1e9 / Double(hz)), hz: hz)
    }
}

/// What `rememberSaveable` has, kept over a restart as Android keeps it for a stopped app.
enum SavedStateFile {
    static func write(_ bytes: [UInt8], to path: String) {
        let part = path + ".part"
        guard let file = fopen(part, "wb") else { return }
        let written = bytes.withUnsafeBytes { fwrite($0.baseAddress, 1, $0.count, file) }
        if fclose(file) == 0, written == bytes.count { rename(part, path) }
    }
    static func read(_ path: String) -> [UInt8] {
        guard let file = fopen(path, "rb") else { return [] }
        defer { fclose(file) }
        var out: [UInt8] = [], buffer = [UInt8](repeating: 0, count: 4096)
        while true {
            let n = fread(&buffer, 1, buffer.count, file)
            if n <= 0 { return out }
            out += buffer[0..<n]
        }
    }
}
#endif
