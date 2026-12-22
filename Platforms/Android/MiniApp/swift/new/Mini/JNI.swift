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
nonisolated(unsafe) var requestFrameID: jmethodID!, measureID: jmethodID!
nonisolated(unsafe) var textBuffer: UnsafeMutablePointer<Int32>!
nonisolated(unsafe) var host: DroidHost!
var jni: UnsafePointer<JNINativeInterface> { UnsafePointer(env.pointee!) }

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
    host = DroidHost(widthPx: Int(w), heightPx: Int(h), density: density) { switch screen { case 1: Feed(); case 2: Markdown(); case 3: Controls(); default: App() } }
    host.requestFrame = { jni.pointee.CallStaticVoidMethodA!(env, bridge, requestFrameID, nil) }
}
@_cdecl("Java_dev_swiftcompose_mini_Bridge_rootLayer")
public func rootLayer(_ e: Env, _ cls: jclass) -> jint { host.rootLayerID }

nonisolated(unsafe) var pending: [Int32] = []
nonisolated(unsafe) var screen: Int32 = 0
@_cdecl("Java_dev_swiftcompose_mini_Bridge_document")
public func document(_ e: Env, _ cls: jclass, _ s: jstring) {
    let f = e.pointee!, c = f.pointee.GetStringUTFChars!(e, s, nil)!
    blocks = parseMarkdown(String(cString: c)); f.pointee.ReleaseStringUTFChars!(e, s, c)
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
    var s: String?
    if let text, let c = e.pointee!.pointee.GetStringUTFChars!(e, text, nil) { s = String(cString: c); e.pointee!.pointee.ReleaseStringUTFChars!(e, text, c) }
    return MainActor.assumeIsolated { host.performSemantics(id, action, x, y, s) } ? 1 : 0
}
@_cdecl("Java_dev_swiftcompose_mini_Bridge_clearFocus")
public func clearFocus(_ e: Env, _ cls: jclass) { host.clearFocus() }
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
