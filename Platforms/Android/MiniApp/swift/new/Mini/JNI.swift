import Android
import Shim
import Shim
import MetalComposeRuntime
@testable import MetalCompose

@_silgen_name("_dispatch_get_main_queue_port_4CF") func mainQueueFD() -> Int32
@_silgen_name("_dispatch_main_queue_callback_4CF") func drainMainQueue(_ msg: UnsafeMutableRawPointer?)

@_silgen_name("ALooper_forThread") func looperForThread() -> OpaquePointer?
@_silgen_name("ALooper_addFd") func looperAddFd(_ l: OpaquePointer?, _ fd: Int32, _ ident: Int32, _ events: Int32,
    _ callback: @convention(c) (Int32, Int32, UnsafeMutableRawPointer?) -> Int32, _ data: UnsafeMutableRawPointer?) -> Int32

public typealias Env = UnsafeMutablePointer<JNIEnv?>
nonisolated(unsafe) var env: Env!
nonisolated(unsafe) var bridge: jclass!
nonisolated(unsafe) var requestFrameID: jmethodID!, measureID: jmethodID!, imeID: jmethodID!, clipboardID: jmethodID!, queryID: jmethodID!, suggestID: jmethodID!, overlaysID: jmethodID!
nonisolated(unsafe) var textBuffer: UnsafeMutablePointer<Int32>!
nonisolated(unsafe) var host: DroidHost!
var jni: UnsafePointer<JNINativeInterface> { UnsafePointer(env.pointee!) }

/// UTF-16 both ways: Java's "UTF-8" writes an emoji as two halves.
func swiftString(_ e: Env, _ s: jstring) -> String {
    let f = e.pointee!.pointee, n = f.GetStringLength!(e, s)
    return String(decoding: [UInt16](unsafeUninitializedCapacity: Int(n)) { b, c in f.GetStringRegion!(e, s, 0, n, b.baseAddress!); c = Int(n) }, as: UTF16.self)
}
func javaString(_ s: String) -> jstring? { let u = Array(s.utf16); return u.withUnsafeBufferPointer { jni.pointee.NewString!(env, $0.baseAddress, jsize($0.count)) } }

/// Everything runs on Android's main thread, including Swift's main queue.
func installMainQueue() {
    let fd = mainQueueFD()
    _ = looperAddFd(looperForThread(), fd, -2, 1, { fd, _, _ in
        var n: UInt64 = 0; _ = read(fd, &n, 8)
        drainMainQueue(nil)
        return 1
    }, nil)
}

func measure(_ s: String, _ size: Float, _ weight: Int32, _ italic: Bool, _ width: Int32, _ maxLines: Int32, _ ellipsis: Bool, _ mono: Bool, _ spans: [Int32]) -> MeasuredText {
    let count = min(spans.count / 9, 1800)
    for i in 0..<count * 9 { textBuffer[i] = spans[i] }
    let u = Array(s.utf16)
    let js = u.withUnsafeBufferPointer { jni.pointee.NewString!(env, $0.baseAddress, jsize($0.count)) }
    let args = [jvalue(l: js), jvalue(f: size), jvalue(i: weight), jvalue(z: italic ? 1 : 0), jvalue(i: width), jvalue(i: maxLines), jvalue(z: ellipsis ? 1 : 0), jvalue(z: mono ? 1 : 0), jvalue(i: Int32(count))]
    let id = jni.pointee.CallStaticIntMethodA!(env, bridge, measureID, args)
    jni.pointee.DeleteLocalRef!(env, js)
    let w = textBuffer!, n = Int(w[0])
    func f(_ i: Int) -> Float { Float(bitPattern: UInt32(bitPattern: w[i])) }
    var out = MeasuredText(id: id, width: f(1), lines: [], exceeded: w[2] != 0)
    for i in 0..<n { let o = 3 + i * 7; out.lines.append((f(o), f(o + 1), f(o + 2), f(o + 3), f(o + 4), Int(w[o + 5]), Int(w[o + 6]))) }
    return out
}

@_cdecl("Java_dev_swiftcompose_mini_Bridge_start")
public func start(_ e: Env, _ cls: jclass, _ text: jobject, _ w: jint, _ h: jint, _ density: jfloat) {
    env = e
    bridge = jni.pointee.NewGlobalRef!(e, cls)
    requestFrameID = jni.pointee.GetStaticMethodID!(e, cls, "requestFrame", "()V")
    measureID = jni.pointee.GetStaticMethodID!(e, cls, "measureText", "(Ljava/lang/String;FIZIIZZI)I")
    textBuffer = jni.pointee.GetDirectBufferAddress!(e, text)!.assumingMemoryBound(to: Int32.self)
    installMainQueue()
    measureText = measure
    host = DroidHost(widthPx: Int(w), heightPx: Int(h), density: density) { switch screen { case 1: Feed(); case 2: Markdown(); case 3: Controls(); case 4: Fields(); default: App() } }
    imeID = jni.pointee.GetStaticMethodID!(e, cls, "ime", "(IIIII)V")
    clipboardID = jni.pointee.GetStaticMethodID!(e, cls, "clipboard", "(Ljava/lang/String;)Ljava/lang/String;")
    queryID = jni.pointee.GetStaticMethodID!(e, cls, "queryText", "(IIIF)F")
    queryText = { id, q, a, x in jni.pointee.CallStaticFloatMethodA!(env, bridge, queryID, [jvalue(i: id), jvalue(i: q.rawValue), jvalue(i: a), jvalue(f: x)]) }
    suggestID = jni.pointee.GetStaticMethodID!(e, cls, "suggestSelection", "(Ljava/lang/String;II)V")
    host.askForSelection = { s, a, b in
        let t = javaString(s); defer { jni.pointee.DeleteLocalRef!(env, t) }
        jni.pointee.CallStaticVoidMethodA!(env, bridge, suggestID, [jvalue(l: t), jvalue(i: a), jvalue(i: b)])
    }
    host.callIme = { w, a, b, c, d in jni.pointee.CallStaticVoidMethodA!(env, bridge, imeID, [jvalue(i: w), jvalue(i: a), jvalue(i: b), jvalue(i: c), jvalue(i: d)]) }
    overlaysID = jni.pointee.GetStaticMethodID!(e, cls, "overlays", "()V")
    host.showOverlays = { w in
        for (i, v) in w.enumerated() { textBuffer[i] = v }
        jni.pointee.CallStaticVoidMethodA!(env, bridge, overlaysID, nil)
    }
    host.clipboard = { set in
        let s = set.map(javaString)
        defer { if let s { jni.pointee.DeleteLocalRef!(env, s) } }
        guard let r = jni.pointee.CallStaticObjectMethodA!(env, bridge, clipboardID, [jvalue(l: s ?? nil)]) else { return nil }
        defer { jni.pointee.DeleteLocalRef!(env, r) }
        return swiftString(env, r)
    }
    host.requestFrame = { jni.pointee.CallStaticVoidMethodA!(env, bridge, requestFrameID, nil) }
}
@_cdecl("Java_dev_swiftcompose_mini_Bridge_rootLayer")
public func rootLayer(_ e: Env, _ cls: jclass) -> jint { host.rootLayerID }

nonisolated(unsafe) var pending: [Int32] = []
nonisolated(unsafe) var screen: Int32 = 0
@_cdecl("Java_dev_swiftcompose_mini_Bridge_document")
public func document(_ e: Env, _ cls: jclass, _ s: jstring) {
    blocks = parseMarkdown(swiftString(e, s))
}
/// Which screen `start` shows: 0 the simple list, 1 the feed, 2 the markdown file, 3 the controls.
@_cdecl("Java_dev_swiftcompose_mini_Bridge_screen")
public func setScreen(_ e: Env, _ cls: jclass, _ s: jint) { screen = s }
/// Words written, 0 when nothing changed, or -n when the buffer needs n words (call `copy` next).
@_cdecl("Java_dev_swiftcompose_mini_Bridge_frame")
public func frame(_ e: Env, _ cls: jclass, _ buffer: jobject, _ nanos: jlong) -> jint {
    guard let out = host.frame(nanos: nanos) else { return 0 }
    pending = out
    return copy(e, cls, buffer)
}
@_cdecl("Java_dev_swiftcompose_mini_Bridge_copy")
public func copy(_ e: Env, _ cls: jclass, _ buffer: jobject) -> jint {
    if Int(jni.pointee.GetDirectBufferCapacity!(e, buffer)) < pending.count * 4 { return -jint(pending.count) }
    let p = jni.pointee.GetDirectBufferAddress!(e, buffer)!
    pending.withUnsafeBytes { p.copyMemory(from: $0.baseAddress!, byteCount: $0.count) }
    return jint(pending.count)
}
/// The semantics tree. Same return value as `frame`.
@_cdecl("Java_dev_swiftcompose_mini_Bridge_semantics")
public func semantics(_ e: Env, _ cls: jclass, _ buffer: jobject) -> jint { pending = host.semanticsWords(); return copy(e, cls, buffer) }
@_cdecl("Java_dev_swiftcompose_mini_Bridge_semanticsAction")
public func semanticsAction(_ e: Env, _ cls: jclass, _ id: jint, _ action: jint, _ x: jfloat, _ y: jfloat, _ text: jstring?) -> jboolean {
    let s = text.map { swiftString(e, $0) }
    return MainActor.assumeIsolated { host.performSemantics(id, action, x, y, s) } ? 1 : 0
}
@_cdecl("Java_dev_swiftcompose_mini_Bridge_clearFocus")
public func clearFocus(_ e: Env, _ cls: jclass) { host.clearFocus() }
/// One InputConnection call on the focused field; the numbers are StatelessInputConnection's.
@_cdecl("Java_dev_swiftcompose_mini_Bridge_imeEdit")
public func imeEdit(_ e: Env, _ cls: jclass, _ op: jint, _ a: jint, _ b: jint, _ text: jstring?) -> jboolean {
    guard host != nil, let f = host.textField else { return 0 }
    let c = f.commands, a = Int(a), b = Int(b), s = text.map { swiftString(e, $0) } ?? ""
    switch op {
    case 1: c.commitText(s, a)
    case 2: c.setComposingRegion(a, b)
    case 3: c.setComposingText(s, a)
    case 4: c.deleteSurroundingText(a, b)
    case 5: c.deleteSurroundingTextInCodePoints(a, b)
    case 6: c.setSelection(a, b)
    case 7: c.finishComposingText()
    case 8: return c.beginBatchEdit() ? 1 : 0
    case 9: return c.endBatchEdit() ? 1 : 0
    case 10: c.closeConnection()
    default: f.imeAction([1: .none, 2: .go, 3: .search, 4: .send, 5: .next, 6: .done, 7: .previous][op == 11 ? a : 0] ?? .default)     // EditorInfo.IME_ACTION_*
    }
    return 1
}
/// 0: the text as shown. 1: selection and options into the shared buffer. Null when no field is focused.
@_cdecl("Java_dev_swiftcompose_mini_Bridge_imeField")
public func imeField(_ e: Env, _ cls: jclass, _ what: jint) -> jstring? {
    guard host != nil, let f = host.textField else { return nil }
    if what == 0 { return javaString(f.shownText) }
    if what == 1 { for (i, v) in f.describe().enumerated() { textBuffer[i] = v } }
    return javaString("")
}
@_cdecl("Java_dev_swiftcompose_mini_Bridge_suggested")
public func suggested(_ e: Env, _ cls: jclass, _ a: jint, _ b: jint) { host.suggested(Int(a), Int(b)) }
@_cdecl("Java_dev_swiftcompose_mini_Bridge_fieldId")
public func fieldId(_ e: Env, _ cls: jclass) -> jint { host?.textField?.id ?? 0 }
@_cdecl("Java_dev_swiftcompose_mini_Bridge_key")
public func key(_ e: Env, _ cls: jclass, _ code: jint, _ meta: jint, _ unicode: jint) -> jboolean { host?.selectionField?.key(code, meta: meta, unicode: UInt32(max(0, unicode))) == true ? 1 : 0 }
/// A finger on a handle: 0 the cursor's, 1 the start of the selection, 2 its end. Positions on the screen.
@_cdecl("Java_dev_swiftcompose_mini_Bridge_handleTouch")
public func handleTouch(_ e: Env, _ cls: jclass, _ which: jint, _ action: jint, _ x: jfloat, _ y: jfloat, _ slop: jfloat) { MainActor.assumeIsolated { host.handleTouch(which, action, xPx: x, yPx: y, slopPx: slop) } }
@_cdecl("Java_dev_swiftcompose_mini_Bridge_menu")
public func menu(_ e: Env, _ cls: jclass, _ item: jint) { host.menu(item) }
@_cdecl("Java_dev_swiftcompose_mini_Bridge_magnifierWidth")
public func magnifierWidth(_ e: Env, _ cls: jclass, _ px: jint) { host.magnifierWidth(px) }
@_cdecl("Java_dev_swiftcompose_mini_Bridge_touch")
public func touch(_ e: Env, _ cls: jclass, _ action: jint, _ x: jfloat, _ y: jfloat, _ t: jlong) { MainActor.assumeIsolated { host.touch(action: Int(action), xPx: x, yPx: y, uptimeMs: t) } }
/// 0 row bodies run, 1 composable bodies recomposed, 2 layers recorded, 3 properties written, 4-6 last recompose/layout/record in µs, 7 texts measured.
@_cdecl("Java_dev_swiftcompose_mini_Bridge_stat")
public func stat(_ e: Env, _ cls: jclass, _ i: jint) -> jint {
    switch i {
    case 0: return jint(rowBodies)
    case 1: return jint(Composer.recomposedBodies)
    case 2: return jint(host.recordedLayers)
    case 3: return jint(host.changedProperties)
    case 4: return jint(host.recomposeMs * 1000)
    case 5: return jint(host.layoutMs * 1000)
    case 6: return jint(host.recordMs * 1000)
    default: return jint(TextLayouter.shared.misses)
    }
}
