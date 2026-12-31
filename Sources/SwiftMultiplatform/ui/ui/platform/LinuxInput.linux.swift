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
    /// The input method's composing text and its caret in it, in code points; -1 for the end.
    case editing(String, cursor: Int = -1)
    case focus(Bool), minimized(Bool), hidden(Bool)
    /// Let go here by another app: files' paths, or a text.
    case dropped(files: [String], text: String?, x: Float, y: Float)
}

/// What the input asks of the window.
@MainActor protocol WindowSystem: AnyObject {
    func setCursor(_ icon: Int32)
    func textInput(_ on: Bool)
    /// The input method forgets what it is composing.
    func resetComposition()
    /// Where the caret is, pixels, for the input method's candidates.
    func textArea(_ caret: CGRect)
    func clipboard(primary: Bool) -> String?
    func setClipboard(_ text: String, primary: Bool)
    /// False when it could not be handed on.
    func openUri(_ uri: String) -> Bool
    /// The picture of a drag that begins; nil when it is over. It is read at once.
    func dragPicture(_ image: Int32?)
    func moveDragPicture(x: Float, y: Float)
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
    /// The input method has composing text.
    private var composing = false
    /// Keys kept from the view while composing: their release is kept too.
    private var composingKeys: Set<Int32> = []
    /// Where the candidates were last put.
    private var placed: CGRect?
    /// Android's codes of the keys an input method works with: the arrows, Tab, Space, Enter, the deleting keys, Escape,
    /// Page Up and Down, Home, End and the keypad's Enter.
    private static let inputMethodKeys: Set<Int32> = [19, 20, 21, 22, 61, 62, 66, 67, 92, 93, 111, 112, 122, 123, 160]
    /// A drag of this app's own. SDL can't hand one to other apps, so it is carried here, from source to target in the same window.
    private struct Drag { var clip: ClipData, begun = false, accepted = false }
    private var drag: Drag?
    var isDragging: Bool { drag != nil }

    init(view: ComposeView, system: WindowSystem) {
        self.view = view
        self.system = system
        view.clipboard = { [unowned system] set in
            if let set { system.setClipboard(set, primary: false); return nil }
            return system.clipboard(primary: false)
        }
        view.startDrag = { [unowned self] shadow, clip, _ in
            guard drag == nil, let clip = ClipData(encoded: clip) else { return false }
            drag = Drag(clip: clip)
            self.system.dragPicture(shadow)
            self.system.moveDragPicture(x: pointer.x, y: pointer.y)
            // After the event that started it: its handlers still run.
            DispatchQueue.main.async { [weak self] in MainActor.assumeIsolated { self?.beginDrag() } }
            return true
        }
        view.openUri = { [unowned system] in system.openUri($0) }
        view.callIme = { [unowned self] what, _, _, _, _ in ime(ImeCall(rawValue: what)) }
        hasPrecisionPointer.value = true
        // A desktop begins in keyboard mode, as Compose's does: whatever can be clicked can be reached with Tab.
        InputModeManager.shared.set(.keyboard)
    }

    /// Text input is on only while something takes text. A desktop has no keyboard to hide: a call to hide it, or Done on a
    /// field that keeps the focus, leaves the input method on.
    private func ime(_ call: ImeCall?) {
        let wanted = view.textField != nil || view.inputRequest != nil
        switch call {
        case .start?, .showKeyboard?, .restart?:
            guard wanted else { return }
            if !isTextInputOn {
                isTextInputOn = true; composing = false; placed = nil
                system.textInput(true)
            } else if call != .showKeyboard {
                // Another field, or the text was changed under the input method.
                dropComposition()
            }
            placeInput()
        case .stop?:
            guard !wanted, isTextInputOn else { return }
            isTextInputOn = false; composing = false
            system.textInput(false)
        default: break
        }
    }
    private func dropComposition() {
        composing = false
        system.resetComposition()
        if let f = view.textField, f.state.composition != nil { f.commands.finishComposingText() }
    }
    /// A press elsewhere keeps what was composed as it is, and the input method starts over.
    private func finishComposing() {
        guard composing else { return }
        if view.textField == nil { _ = view.inputConnection?.finishComposingText() }
        dropComposition()
    }

    /// The candidates go by the caret. Called after each layout.
    func placeInput() {
        guard isTextInputOn, let f = view.textField, f.state.selection.collapsed else { return }
        let r = f.shown(f.cursorRect().offsetBy(dx: f.textOrigin.x, dy: f.textOrigin.y)), d = view.scale
        let area = CGRect(x: r.minX * d, y: r.minY * d, width: max(1, r.width * d), height: r.height * d)
        guard area != placed else { return }
        placed = area
        system.textArea(area)
    }

    func updateCursor() { system.setCursor(view.pointerIconCode(xPx: pointer.x, yPx: pointer.y)) }

    private func send(_ action: AndroidTouch, _ changed: Int64, _ list: [AndroidFinger], _ time: Int64, _ meta: Int32) {
        view.touchMeta = meta
        view.touch(action, changed: changed, list, uptimeMs: time)
    }
    private func mouseFinger() -> AndroidFinger { AndroidFinger(id: 0, x: pointer.x, y: pointer.y, pressure: 1, type: .mouse) }
    /// `v` is the hover's pointer id plus one: the mouse hovers and presses as one pointer.
    private func hover(_ over: Bool) { _ = view.mouse(over ? 1 : 2, xPx: pointer.x, yPx: pointer.y, h: 0, v: 1, hf: 0, vf: 0) }
    private var pointerInside: Bool {
        let w = Float(view.size.width * view.scale), h = Float(view.size.height * view.scale)
        return pointer.x >= 0 && pointer.y >= 0 && pointer.x < w && pointer.y < h
    }
    /// The window lost the focus: no release will follow for what is down.
    private func cancelPresses() {
        let time = Int64(CACurrentMediaTime() * 1000)
        if pressed != 0 { send(.cancel, 0, [mouseFinger()], time, 0); pressed = 0 }
        view.mouseButtons = 0
        if !fingers.isEmpty { send(.cancel, 0, fingers, time, 0); fingers = [] }
    }
    /// What reaches the window shows that it can be seen: a compositor may report it covered and never say when it is back.
    private func seen(_ event: WindowEvent) {
        guard hidden else { return }
        switch event {
        case .move, .button, .wheel, .finger, .key: hidden = false; lifecycle()
        default: break
        }
    }

    /// Minimised or hidden: created. Without the focus: started. Else resumed, as Compose for desktop.
    private func lifecycle() { view.moveLifecycle(minimized || hidden ? 1 : focused ? 3 : 2) }

    // As Android: the gesture that started the drag is cancelled, then the view hears of the drag alone.
    private func beginDrag() {
        guard let d = drag, !d.begun else { return }
        let time = Int64(CACurrentMediaTime() * 1000)
        if pressed != 0 { send(.cancel, 0, [mouseFinger()], time, 0) }
        if !fingers.isEmpty { send(.cancel, 0, fingers, time, 0) }
        drag?.begun = true
        let accepted = tellDrag(1, d.clip, local: true)
        drag?.accepted = accepted
        if accepted { tellDrag(5, d.clip, local: true); tellDrag(2, d.clip, local: true) }
    }
    @discardableResult private func tellDrag(_ action: Int32, _ clip: ClipData, local: Bool) -> Bool {
        view.androidDragAndDropManager.onDrag(action, CGPoint(x: CGFloat(pointer.x) / view.scale, y: CGFloat(pointer.y) / view.scale), clip, local: local)
    }
    private func moveDrag(_ d: Drag) {
        system.moveDragPicture(x: pointer.x, y: pointer.y)
        if d.accepted { tellDrag(2, d.clip, local: true) }
    }
    private func endDrag(_ d: Drag, dropped: Bool) {
        drag = nil; pressed = 0; fingers = []
        system.dragPicture(nil)
        guard d.accepted else { return }
        if dropped { tellDrag(3, d.clip, local: true) } else { tellDrag(6, d.clip, local: true) }
        tellDrag(4, d.clip, local: true)
    }
    /// True when the event belongs to the drag.
    private func handleDrag(_ event: WindowEvent) -> Bool {
        beginDrag()
        guard let d = drag else { return false }
        switch event {
        case let .move(x, y, _, _, _): pointer = (x, y); moveDrag(d); return true
        case .leave: return true
        case let .button(_, x, y, buttons, _, _):
            pointer = (x, y); view.mouseButtons = buttons
            if buttons == 0 { moveDrag(d); endDrag(d, dropped: true) }
            return true
        case let .finger(action, id, x, y, _, _):
            // Other fingers have no part in it.
            guard action == .cancel || fingers.first?.id == id else { return true }
            if action != .cancel { pointer = (x, y); moveDrag(d) }
            if action == .up || action == .cancel { endDrag(d, dropped: action == .up) }
            return true
        case let .key(down, code, _, _):
            if code == 111, down { endDrag(d, dropped: false) }
            return code == 111
        case .focus(false), .hidden(true), .minimized(true): endDrag(d, dropped: false); return false
        default: return false
        }
    }
    /// SDL doesn't say what another app's drag carries before it is let go: targets hear of it only then, all at once.
    private func drop(_ clip: ClipData) {
        guard tellDrag(1, clip, local: false) else { return }
        for action: Int32 in [5, 2, 3, 4] { tellDrag(action, clip, local: false) }
    }
    static func fileUri(_ path: String) -> String {
        guard path.hasPrefix("/") else { return path }
        let plain = Set("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~/!$&'()*+,;=:@".utf8), hex = Array("0123456789ABCDEF")
        return "file://" + path.utf8.map { plain.contains($0) ? String(UnicodeScalar($0)) : "%\(hex[Int($0 >> 4)])\(hex[Int($0 & 15)])" }.joined()
    }

    func handle(_ event: WindowEvent) {
        seen(event)
        if drag != nil, handleDrag(event) { return }
        switch event {
        case let .dropped(files, text, x, y):
            pointer = (x, y)
            if !files.isEmpty { drop(ClipData(.init(label: "files", mimeTypes: ["text/uri-list"]), files.map { .init(uri: Self.fileUri($0)) })) }
            else if let text { drop(.newPlainText("text", text)) }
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
                finishComposing()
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
                    if let f = view.textField, f.editable, let t = system.clipboard(primary: true), !t.isEmpty { f.commands.commitText(t, 1) }
                } else if buttons == 0, let t = view.primaryText, !t.isEmpty {
                    system.setClipboard(t, primary: true)
                }
                // What is under the pointer now is hovered, also after a drag that went elsewhere or out of the window.
                if buttons == 0 { hover(pointerInside) }
            }
        case let .wheel(x, y, notchesX, notchesY, meta):
            // A notched wheel says whole numbers.
            let precise = abs(notchesX - notchesX.rounded()) > 0.001 || abs(notchesY - notchesY.rounded()) > 0.001
            view.scrollWheel(xPx: x, yPx: y, notchesX: notchesX, notchesY: notchesY, precise: precise, shift: meta & 1 != 0)
        case let .finger(action, id, x, y, pressure, time):
            let finger = AndroidFinger(id: id, x: x, y: y, pressure: pressure, type: .touch)
            if fingers.isEmpty || fingers.first?.id == id { pointer = (x, y) }
            view.mouseButtons = 0
            switch action {
            case .down:
                finishComposing()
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
            // Keys belong to the input method while it composes: Enter must not end the line, nor Escape go back.
            let shortcut = meta & (0x1000 | 0x10000) != 0
            if down, composing, !shortcut, Self.inputMethodKeys.contains(code) { composingKeys.insert(code); return }
            if composingKeys.remove(code) != nil, !down { return }
            // While text input is on, what a key types arrives as text.
            let used = view.key(code, meta: meta, unicode: isTextInputOn && !shortcut ? 0 : unicode, down: down)
            // Compose for desktop: Escape is Back.
            if !used, !down, code == 111 { _ = view.goBack(from: .escapeKey) }
        // The input method also says "nothing is being composed" when the caret or the selection moved. Without a composition that
        // changes nothing: put in as text, it would replace what is selected, and selecting with the mouse deleted it.
        case let .text(text):
            composing = false
            if view.textField == nil { _ = connection()?.commitText(text, 1); return }      // an editor of the app's own
            guard let f = view.textField, !text.isEmpty || f.state.composition != nil else { return }
            f.commands.commitText(text, 1)
        case let .editing(marked, cursor):
            composing = !marked.isEmpty
            if view.textField == nil {
                guard let c = connection() else { return }
                _ = c.setComposingText(marked, 1)
                if marked.isEmpty { _ = c.finishComposingText() }
                return
            }
            guard let f = view.textField, !marked.isEmpty || f.state.composition != nil else { return }
            _ = f.commands.beginBatchEdit()
            f.commands.setComposingText(marked, 1)
            if marked.isEmpty {
                f.commands.finishComposingText()
            } else if cursor >= 0 {
                let into = String(marked.unicodeScalars.prefix(cursor)).utf16.count
                f.commands.edit { b in if let c = b.composition { b.selection = TextRange(c.min + into) } }
            }
            _ = f.commands.endBatchEdit()
        case let .focus(on):
            focused = on
            if !on { cancelPresses() }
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
