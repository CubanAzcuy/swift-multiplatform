#if os(Android)
import Android
import SwiftMultiplatformFoundation
// Apps get the drawing types, as with UIKit, but not URL, Data and the like: those would clash with Foundation's in an app that uses it.
@_exported import Android
@_exported import Dispatch
@_exported import func SwiftMultiplatformFoundation.CACurrentMediaTime
@_exported import struct SwiftMultiplatformFoundation.CGAffineTransform
@_exported import enum SwiftMultiplatformFoundation.CGPathElementType
@_exported import struct SwiftMultiplatformFoundation.CGPathElement
@_exported import enum SwiftMultiplatformFoundation.CGLineCap
@_exported import enum SwiftMultiplatformFoundation.CGLineJoin
@_exported import enum SwiftMultiplatformFoundation.CGPathFillRule
@_exported import class SwiftMultiplatformFoundation.CGPath
@_exported import class SwiftMultiplatformFoundation.CGMutablePath
@_exported import struct SwiftMultiplatformFoundation.simd_float4x4
@_exported import func SwiftMultiplatformFoundation.simd_reduce_max
@_exported import func SwiftMultiplatformFoundation.simd_abs
@_exported import func SwiftMultiplatformFoundation.simd_min
@_exported import func SwiftMultiplatformFoundation.simd_max
@_exported import enum SwiftMultiplatformFoundation.UIAccessibility
@_exported import struct SwiftMultiplatformFoundation.UIKeyModifierFlags
@_exported import enum SwiftMultiplatformFoundation.UIKeyboardHIDUsage
@_exported import class SwiftMultiplatformFoundation.UIKey
@_exported import func SwiftMultiplatformFoundation.axisRotation
@_exported import func SwiftMultiplatformFoundation.simd_dot
@_exported import func SwiftMultiplatformFoundation.simd_clamp
@_exported import typealias SwiftMultiplatformFoundation.CGFloat
@_exported import struct SwiftMultiplatformFoundation.CGPoint
@_exported import struct SwiftMultiplatformFoundation.CGSize
@_exported import struct SwiftMultiplatformFoundation.CGVector
@_exported import struct SwiftMultiplatformFoundation.CGRect
@_exported import enum SwiftMultiplatformFoundation.UIReturnKeyType
@_exported import enum SwiftMultiplatformFoundation.UIKeyboardType
@_exported import enum SwiftMultiplatformFoundation.UITextAutocapitalizationType
@_exported import struct SwiftMultiplatformFoundation.UITextContentType
import SwiftMultiplatformRuntime

// The calls between ComposeView.android.kt and ComposeView.android.swift. Android only finds functions that are public.

/// What an Android app shows. An app's Swift code has one function that Android calls when it starts:
///
///     @_cdecl("compose_main") func main_() { ComposeApp.setContent { App() } }
public enum ComposeApp {
    nonisolated(unsafe) static var content: () -> Void = {}
    nonisolated(unsafe) static var screens: [String: () -> Void] = [:]
    public static func setContent(_ content: @escaping () -> Void) { self.content = content }
    /// Another screen, for a ComposeView that asks for it by name (`setContent("name")`, or `app:screen` in XML).
    public static func setContent(_ name: String, _ content: @escaping () -> Void) { screens[name] = content }
    static func content(named name: String) -> () -> Void {
        if name.isEmpty { return content }
        if let c = screens[name] { return c }
        print("Compose: no screen is named \(name)")
        return content
    }
}
@_silgen_name("compose_main") private func appMain()

@_silgen_name("_dispatch_get_main_queue_port_4CF") func mainQueueFD() -> Int32
@_silgen_name("_dispatch_main_queue_callback_4CF") func drainMainQueue(_ msg: UnsafeMutableRawPointer?)

@_silgen_name("ALooper_forThread") func looperForThread() -> OpaquePointer?
@_silgen_name("ALooper_addFd") func looperAddFd(_ l: OpaquePointer?, _ fd: Int32, _ ident: Int32, _ events: Int32,
    _ callback: @convention(c) (Int32, Int32, UnsafeMutableRawPointer?) -> Int32, _ data: UnsafeMutableRawPointer?) -> Int32

public typealias JNIEnvironment = UnsafeMutablePointer<JNIEnv?>
private typealias Env = UnsafeMutablePointer<JNIEnv?>
nonisolated(unsafe) private var env: Env!
nonisolated(unsafe) private(set) var bridge: jclass!
nonisolated(unsafe) private var warmTextID: jmethodID!, measuredPartID: jmethodID!, paragraphRoomID: jmethodID!
nonisolated(unsafe) private var edgeID: jmethodID!, watchFramesID: jmethodID!, frameRateID: jmethodID!, requestFrameID: jmethodID!, measureID: jmethodID!, rippleID: jmethodID!, imeID: jmethodID!, clipboardID: jmethodID!, queryID: jmethodID!, suggestID: jmethodID!, overlaysID: jmethodID!, openUriID: jmethodID!, timeoutID: jmethodID!
nonisolated(unsafe) private var textBuffer: UnsafeMutablePointer<Int32>!
private var host: ComposeView! { ComposeView.current }
nonisolated(unsafe) private var selectViewID: jmethodID!
/// A call that belongs to one view, made whenever that view asks, not only while it is the current one.
private func on<T>(_ view: Int32, _ body: () -> T) -> T {
    let was = jni.pointee.CallStaticIntMethodA!(env, bridge, selectViewID, [jvalue(i: view)])
    defer { if was != view { _ = jni.pointee.CallStaticIntMethodA!(env, bridge, selectViewID, [jvalue(i: was)]) } }
    return body()
}
/// Kotlin's calls from now on are about this view.
@_cdecl("Java_dev_swiftmultiplatform_Bridge_current")
public func current(_ e: JNIEnvironment, _ cls: jclass, _ view: jint) { ComposeView.current = ComposeView.all[view] }
@_cdecl("Java_dev_swiftmultiplatform_Bridge_imeControlChanged")
public func imeControlChanged(_ e: JNIEnvironment, _ cls: jclass, _ view: jint, _ ready: jboolean) {
    WindowInsetsNestedScrollConnection.controlChanged(view, ready: ready != 0)
}
@_cdecl("Java_dev_swiftmultiplatform_Bridge_clearViewModels")
public func clearViewModels(_ e: JNIEnvironment, _ cls: jclass, _ store: jint) { ComposeView.clearViewModels(store) }
private var jni: UnsafePointer<JNINativeInterface> { UnsafePointer(env.pointee!) }

/// UTF-16 both ways: Java's "UTF-8" writes an emoji as two halves.
func swiftString(_ e: JNIEnvironment, _ s: jstring) -> String {
    let f = e.pointee!.pointee, n = f.GetStringLength!(e, s)
    return String(decoding: [UInt16](unsafeUninitializedCapacity: Int(n)) { b, c in f.GetStringRegion!(e, s, 0, n, b.baseAddress!); c = Int(n) }, as: UTF16.self)
}
private func javaString(_ s: String) -> jstring? { let u = Array(s.utf16); return u.withUnsafeBufferPointer { jni.pointee.NewString!(env, $0.baseAddress, jsize($0.count)) } }

/// Everything runs on Android's main thread, including Swift's main queue.
private func installMainQueue() {
    let fd = mainQueueFD()
    _ = looperAddFd(looperForThread(), fd, -2, 1, { fd, _, _ in
        var n: UInt64 = 0; _ = read(fd, &n, 8)
        drainMainQueue(nil)
        return 1
    }, nil)
}

/// The spans and what Android alone reads, in the shared buffer, or in one of its own when they are more than that holds; the number of
/// spans.
private func writeParagraph(_ spans: [Int32], _ look: ParagraphLook) -> Int {
    let count = spans.count / 9, need = count * 9 + 1 + look.extra.count
    var to = textBuffer!
    if need > 16 * 1024 {
        let room = jni.pointee.CallStaticObjectMethodA!(env, bridge, paragraphRoomID, [jvalue(i: Int32(need))])
        to = jni.pointee.GetDirectBufferAddress!(env, room)!.assumingMemoryBound(to: Int32.self)      // Kotlin keeps the buffer until it has read it
        jni.pointee.DeleteLocalRef!(env, room)
    }
    for i in 0..<count * 9 { to[i] = spans[i] }
    to[count * 9] = Int32(look.extra.count)
    for (i, v) in look.extra.enumerated() { to[count * 9 + 1 + i] = v }
    return count
}

private func javaText(_ s: String) -> jstring? {
    let u = Array(s.utf16)
    return u.withUnsafeBufferPointer { jni.pointee.NewString!(env, $0.baseAddress, jsize($0.count)) }
}

private func warm(_ executor: JavaObject, _ s: String, _ size: Float, _ weight: Int32, _ italic: Bool, _ face: Int32, _ spans: [Int32], _ look: ParagraphLook) {
    let count = writeParagraph(spans, look)
    let js = javaText(s)
    let args = [jvalue(l: executor.ref), jvalue(l: js), jvalue(f: size), jvalue(i: weight), jvalue(z: italic ? 1 : 0), jvalue(i: face), jvalue(i: Int32(count)),
                jvalue(f: look.letterSpacing), jvalue(f: look.lineHeight), jvalue(i: look.bits), jvalue(f: look.fontScale)]
    jni.pointee.CallStaticVoidMethodA!(env, bridge, warmTextID, args)
    jni.pointee.DeleteLocalRef!(env, js)
}

private func measure(_ s: String, _ size: Float, _ weight: Int32, _ italic: Bool, _ width: Int32, _ maxLines: Int32, _ ellipsis: Bool, _ face: Int32, _ spans: [Int32], _ look: ParagraphLook) -> MeasuredText {
    let count = writeParagraph(spans, look)
    let js = javaText(s)
    let args = [jvalue(l: js), jvalue(f: size), jvalue(i: weight), jvalue(z: italic ? 1 : 0), jvalue(i: width), jvalue(i: maxLines), jvalue(z: ellipsis ? 1 : 0), jvalue(i: face), jvalue(i: Int32(count)),
                jvalue(i: look.minWidth), jvalue(f: look.letterSpacing), jvalue(f: look.lineHeight), jvalue(i: look.bits), jvalue(f: look.fontScale)]
    let id = jni.pointee.CallStaticIntMethodA!(env, bridge, measureID, args)
    jni.pointee.DeleteLocalRef!(env, js)
    guard textBuffer[2] & 2 != 0 else { return readMeasured(id, textBuffer) }
    // More lines than the shared buffer holds: they come in pieces.
    let total = Int(textBuffer[3])
    var all: [Int32] = []
    all.reserveCapacity(total)
    while all.count < total {
        jni.pointee.CallStaticVoidMethodA!(env, bridge, measuredPartID, [jvalue(i: Int32(all.count))])
        all.append(contentsOf: UnsafeBufferPointer(start: textBuffer, count: min(16 * 1024, total - all.count)))
    }
    return all.withUnsafeMutableBufferPointer { readMeasured(id, $0.baseAddress!) }
}

/// The lines and placeholders that Kotlin's `keep` found.
private func readMeasured(_ id: Int32, _ w: UnsafeMutablePointer<Int32>) -> MeasuredText {
    let n = Int(w[0])
    func f(_ i: Int) -> Float { Float(bitPattern: UInt32(bitPattern: w[i])) }
    var out = MeasuredText(id: id, width: f(1), lines: [], exceeded: w[2] & 1 != 0)
    for i in 0..<n { let o = 3 + i * 8; out.lines.append((f(o), f(o + 1), f(o + 2), f(o + 3), f(o + 4), Int(w[o + 5]), Int(w[o + 6]))); out.flags.append(w[o + 7]) }
    let places = 3 + n * 8
    out.placeholders = (0..<Int(w[places])).map { i in
        let o = places + 1 + i * 5
        return w[o] == 0 ? nil : CGRect(x: CGFloat(f(o + 1)), y: CGFloat(f(o + 2)), width: CGFloat(f(o + 3) - f(o + 1)), height: CGFloat(f(o + 4) - f(o + 2)))
    }
    return out
}

/// What Kotlin's `ComposeView.writeWindow` put in the shared buffer.
private func readWindow() -> AndroidWindow {
    let w = textBuffer!, d = CGFloat(Float(bitPattern: UInt32(bitPattern: w[2]))), flags = w[4]
    androidShowsPasswords = flags & 256 != 0
    androidShowsKeyboardPasswords = flags & (1 << 21) != 0
    androidIsTelevision = flags & 1024 != 0
    let facts = AndroidDeviceFacts(bits: flags >> 11)
    if androidDevice.untrackedValue != facts { androidDevice.value = facts }
    let precise = flags & 128 != 0
    if hasPrecisionPointer.value != precise { hasPrecisionPointer.value = precise }
    InputModeManager.shared.set(flags & 512 != 0 ? .keyboard : .touch)
    // After the six words: how many folds, then five words each (left, top, right, bottom in pixels, flags).
    let folds = (0..<Int(w[6])).map { i -> FoldingFeature in
        let o = 7 + i * 5, bits = w[o + 4]
        return FoldingFeature(bounds: Rect(left: CGFloat(w[o]) / d, top: CGFloat(w[o + 1]) / d, right: CGFloat(w[o + 2]) / d, bottom: CGFloat(w[o + 3]) / d),
                              orientation: bits & 1 != 0 ? .vertical : .horizontal, state: bits & 2 != 0 ? .halfOpened : .flat,
                              isSeparating: bits & 4 != 0, occlusionType: bits & 8 != 0 ? .full : .none)
    }
    // Then AndroidViewConfiguration's values.
    let t = 7 + Int(w[6]) * 5
    let weightAdjustment = Int(w[t + 7])
    if weightAdjustment != androidFontWeightAdjustment { androidFontWeightAdjustment = weightAdjustment; TextLayouter.shared.clear() }
    var touch = ViewConfiguration()
    touch.longPressTimeoutMillis = Int64(w[t]); touch.doubleTapTimeoutMillis = Int64(w[t + 1]); touch.touchSlop = CGFloat(w[t + 2]) / d
    touch.maximumFlingVelocity = CGFloat(w[t + 3]) / d; touch.minimumFlingVelocity = CGFloat(w[t + 4]) / d
    if w[t + 5] >= 0 { touch.handwritingSlop = CGFloat(w[t + 5]) / d; touch.handwritingGestureLineMargin = CGFloat(w[t + 6]) / d }
    var window = AndroidWindow(width: CGFloat(w[0]) / d, height: CGFloat(w[1]) / d, density: d, fontScale: CGFloat(Float(bitPattern: UInt32(bitPattern: w[3]))),
                         isNight: flags & 1 != 0, isRtl: flags & 2 != 0, isFocused: flags & 4 != 0, touchExploration: flags & 8 != 0, switchAccess: flags & 16 != 0, voiceAccess: flags & (1 << 20) != 0,
                         reducesMotion: flags & 32 != 0, bold: flags & 64 != 0, dialogWidth: CGFloat(w[5]) / d, foldingFeatures: folds, viewConfiguration: touch)
    window.fontWeightAdjustment = weightAdjustment
    window.animatorDurationScale = Float(bitPattern: UInt32(bitPattern: w[t + 8]))
    window.configurationWords = (0..<13).map { w[t + 9 + $0] }
    window.padding = (0..<4).map { CGFloat(w[t + 22 + $0]) / d }
    return window
}
@_cdecl("Java_dev_swiftmultiplatform_Bridge_rippleChanged")
public func rippleChanged(_ e: JNIEnvironment, _ cls: jclass, _ id: jint) { RippleNode.changed(id) }

/// Before `start` or `rejoin`: the view is in an `AndroidView` (`view`) of the ComposeView `owner`.
@_cdecl("Java_dev_swiftmultiplatform_Bridge_parentComposition")
public func parentComposition(_ e: JNIEnvironment, _ cls: jclass, _ view: jint, _ owner: jint) {
    ComposeView.parentLocals = ViewFactoryHolder.all[view]?.value?.locals
    ComposeView.parentRecomposer = ComposeView.all[owner]?.recomposer
}
/// Before `start` or `rejoin`: what the view tree names as the parent, a window's recomposer (over 0) or a context set from
/// Swift (under 0).
@_cdecl("Java_dev_swiftmultiplatform_Bridge_treeComposition")
public func treeComposition(_ e: JNIEnvironment, _ cls: jclass, _ number: jint) {
    env = e
    if bridge == nil { pendingTreeComposition = number; return }      // the first view: `start` has no tables yet
    useTreeComposition(number)
}
nonisolated(unsafe) private var pendingTreeComposition: jint = 0
private func useTreeComposition(_ number: jint) {
    if number > 0 { ComposeView.parentRecomposer = ComposeView.windowRecomposer(number) }
    else if let context = ComposeView.viewContexts[number] { ComposeView.parentViewContext = context }
}
/// The view is in another window than the one it composed for.
@_cdecl("Java_dev_swiftmultiplatform_Bridge_rejoin")
public func rejoin(_ e: JNIEnvironment, _ cls: jclass) {
    if let window = ComposeView.parentRecomposer { host?.joinWindow(window) }
    ComposeView.parentRecomposer = nil; ComposeView.parentViewContext = nil
}
@_cdecl("Java_dev_swiftmultiplatform_Bridge_detached")
public func detached(_ e: JNIEnvironment, _ cls: jclass, _ on: jboolean) { host?.setDetached(on != 0) }
@_cdecl("Java_dev_swiftmultiplatform_Bridge_tick")
public func tick(_ e: JNIEnvironment, _ cls: jclass, _ number: jint, _ nanos: jlong) {
    env = e
    MainActor.assumeIsolated { ComposeView.tick(number, nanos) }
}
@_cdecl("Java_dev_swiftmultiplatform_Bridge_pauseRecomposer")
public func pauseRecomposer(_ e: JNIEnvironment, _ cls: jclass, _ number: jint, _ paused: jboolean) { ComposeView.pauseRecomposer(number, paused != 0) }
@_cdecl("Java_dev_swiftmultiplatform_Bridge_cancelRecomposer")
public func cancelRecomposer(_ e: JNIEnvironment, _ cls: jclass, _ number: jint) { ComposeView.cancelRecomposer(number) }

/// Runs again when Android makes the activity again; the app's own `compose_main` runs once.
@_cdecl("Java_dev_swiftmultiplatform_Bridge_start")
public func start(_ e: JNIEnvironment, _ cls: jclass, _ view: jint, _ screen: jstring, _ store: jint, _ text: jobject, _ saved: jbyteArray?) {
    env = e
    let shared = jni.pointee.GetDirectBufferAddress!(e, text)!.assumingMemoryBound(to: Int32.self)
    textBuffer = shared
    let window = readWindow()     // before anything else uses the buffer
    if bridge == nil {
        bridge = jni.pointee.NewGlobalRef!(e, cls)
        requestFrameID = jni.pointee.GetStaticMethodID!(e, cls, "requestFrame", "(I)V")
        watchFramesID = jni.pointee.GetStaticMethodID!(e, cls, "watchFrames", "(IZ)V")
        frameRateID = jni.pointee.GetStaticMethodID!(e, cls, "preferFrameRate", "(IF)V")
        selectViewID = jni.pointee.GetStaticMethodID!(e, cls, "selectView", "(I)I")
        measureID = jni.pointee.GetStaticMethodID!(e, cls, "measureText", "(Ljava/lang/String;FIZIIZIIIFFIF)I")
        rippleID = jni.pointee.GetStaticMethodID!(e, cls, "ripple", "(IIFFIIIIZ)V")
        changeRipple = { what, id, at, size, radius, color, bounded in
            jni.pointee.CallStaticVoidMethodA!(env, bridge, rippleID, [jvalue(i: what), jvalue(i: id), jvalue(f: Float(at.x)), jvalue(f: Float(at.y)), jvalue(i: size.x), jvalue(i: size.y),
                                                                      jvalue(i: radius), jvalue(i: color), jvalue(z: bounded ? 1 : 0)])
        }
        edgeID = jni.pointee.GetStaticMethodID!(e, cls, "edge", "(IIIFF)F")
        changeEdge = { id, what, side, a, b in
            jni.pointee.CallStaticFloatMethodA!(env, bridge, edgeID, [jvalue(i: id), jvalue(i: what.rawValue), jvalue(i: side), jvalue(f: a), jvalue(f: b)])
        }
        installMainQueue()
        timeoutID = jni.pointee.GetStaticMethodID!(e, cls, "recommendedTimeout", "(II)I")
        askRecommendedTimeout = { t, f in jni.pointee.CallStaticIntMethodA!(env, bridge, timeoutID, [jvalue(i: t), jvalue(i: f)]) }
        let stringID = jni.pointee.GetStaticMethodID!(e, cls, "string", "(Ljava/lang/String;)Ljava/lang/String;")
        androidString = { name in
            let n = javaString(name); defer { jni.pointee.DeleteLocalRef!(env, n) }
            guard let r = jni.pointee.CallStaticObjectMethodA!(env, bridge, stringID, [jvalue(l: n)]) else { return nil }
            defer { jni.pointee.DeleteLocalRef!(env, r) }
            return swiftString(env, r)
        }
        measureText = measure
        paragraphRoomID = jni.pointee.GetStaticMethodID!(e, cls, "paragraphRoom", "(I)Ljava/nio/ByteBuffer;")
        measuredPartID = jni.pointee.GetStaticMethodID!(e, cls, "measuredPart", "(I)V")
        warmTextID = jni.pointee.GetStaticMethodID!(e, cls, "measureTextInBackground", "(Ljava/util/concurrent/Executor;Ljava/lang/String;FIZIIFFIF)V")
        warmText = warm
        connectBitmaps(e, cls)
        appMain()
        let tickID = jni.pointee.GetStaticMethodID!(e, cls, "requestTick", "(I)V")
        ComposeView.requestTick = { n in jni.pointee.CallStaticVoidMethodA!(env, bridge, tickID, [jvalue(i: n)]) }
        ComposeView.select = { n, body in on(n, body) }
    }
    if pendingTreeComposition != 0 { useTreeComposition(pendingTreeComposition); pendingTreeComposition = 0 }
    var bytes: [UInt8] = []
    if let saved {
        let n = jni.pointee.GetArrayLength!(e, saved)
        bytes = [UInt8](unsafeUninitializedCapacity: Int(n)) { b, c in
            b.withMemoryRebound(to: jbyte.self) { jni.pointee.GetByteArrayRegion!(e, saved, 0, n, $0.baseAddress!) }; c = Int(n)
        }
    }
    let content = ComposeApp.content(named: swiftString(e, screen))
    let viewId = Int32(truncatingIfNeeded: JavaObject.call("dev.swiftmultiplatform.Bridge", "view", .int(view)).object?.call("getId").int ?? -1)
    let host = ComposeView(window, number: view, store: store, viewId: viewId, saved: bytes) { content() }
    openUriID = jni.pointee.GetStaticMethodID!(e, cls, "openUri", "(Ljava/lang/String;)Z")
    host.openUri = { s in
        let t = javaString(s); defer { jni.pointee.DeleteLocalRef!(env, t) }
        var opened = false
        on(view) { opened = jni.pointee.CallStaticBooleanMethodA!(env, bridge, openUriID, [jvalue(l: t)]) != 0 }
        return opened
    }
    imeID = jni.pointee.GetStaticMethodID!(e, cls, "ime", "(IIIII)V")
    clipboardID = jni.pointee.GetStaticMethodID!(e, cls, "clipboard", "(Ljava/lang/String;)Ljava/lang/String;")
    queryID = jni.pointee.GetStaticMethodID!(e, cls, "queryText", "(IIIF)F")
    queryText = { id, q, a, x in onThisThread { e, f in f.CallStaticFloatMethodA!(e, bridge, queryID, [jvalue(i: id), jvalue(i: q.rawValue), jvalue(i: a), jvalue(f: x)]) } }
    let selectionID = jni.pointee.GetStaticMethodID!(e, cls, "selectionRects", "(III)I")
    querySelection = { id, a, b in
        let n = Int(jni.pointee.CallStaticIntMethodA!(env, bridge, selectionID, [jvalue(i: id), jvalue(i: a), jvalue(i: b)]))
        return (0..<n).map { i in
            (Int(textBuffer[i * 3]), Float(bitPattern: UInt32(bitPattern: textBuffer[i * 3 + 1])), Float(bitPattern: UInt32(bitPattern: textBuffer[i * 3 + 2])))
        }
    }
    let pathOpID = jni.pointee.GetStaticMethodID!(e, cls, "pathOp", "([F[FIF)[F")
    // Path.combine may be called from any thread.
    androidPathOp = { a, b, op, tolerance in
        onThisThread { env, f -> [Float]? in
            func array(_ w: [Float]) -> jfloatArray? { let r = f.NewFloatArray!(env, jsize(w.count)); f.SetFloatArrayRegion!(env, r, 0, jsize(w.count), w); return r }
            let x = array(a), y = array(b)
            defer { f.DeleteLocalRef!(env, x); f.DeleteLocalRef!(env, y) }
            guard let out = f.CallStaticObjectMethodA!(env, bridge, pathOpID, [jvalue(l: x), jvalue(l: y), jvalue(i: op), jvalue(f: tolerance)]) else { return nil }
            defer { f.DeleteLocalRef!(env, out) }
            let n = f.GetArrayLength!(env, out)
            return [Float](unsafeUninitializedCapacity: Int(n)) { b, c in f.GetFloatArrayRegion!(env, out, 0, n, b.baseAddress!); c = Int(n) }
        }
    }
    suggestID = jni.pointee.GetStaticMethodID!(e, cls, "suggestSelection", "(Ljava/lang/String;II)V")
    host.askForSelection = { s, a, b in
        let t = javaString(s); defer { jni.pointee.DeleteLocalRef!(env, t) }
        on(view) { jni.pointee.CallStaticVoidMethodA!(env, bridge, suggestID, [jvalue(l: t), jvalue(i: a), jvalue(i: b)]) }
    }
    host.callIme = { w, a, b, c, d in on(view) { jni.pointee.CallStaticVoidMethodA!(env, bridge, imeID, [jvalue(i: w), jvalue(i: a), jvalue(i: b), jvalue(i: c), jvalue(i: d)]) } }
    let imeControlID = jni.pointee.GetStaticMethodID!(e, cls, "imeControl", "(II)I")
    askImeControl = { v, what, value in on(v) { jni.pointee.CallStaticIntMethodA!(env, bridge, imeControlID, [jvalue(i: what.rawValue), jvalue(i: value)]) } }
    overlaysID = jni.pointee.GetStaticMethodID!(e, cls, "overlays", "()V")
    host.showOverlays = { w in
        for (i, v) in w.enumerated() { textBuffer[i] = v }
        on(view) { jni.pointee.CallStaticVoidMethodA!(env, bridge, overlaysID, nil) }
    }
    host.clipboard = { set in
        let s = set.map(javaString)
        defer { if let s { jni.pointee.DeleteLocalRef!(env, s) } }
        guard let r = on(view, { jni.pointee.CallStaticObjectMethodA!(env, bridge, clipboardID, [jvalue(l: s ?? nil)]) }) else { return nil }
        defer { jni.pointee.DeleteLocalRef!(env, r) }
        return swiftString(env, r)
    }
    let clipID = jni.pointee.GetStaticMethodID!(e, cls, "clip", "(Ljava/lang/String;)Ljava/lang/String;"), dragID = jni.pointee.GetStaticMethodID!(e, cls, "startDrag", "(ILjava/lang/String;I)Z")
    let permissionID = jni.pointee.GetStaticMethodID!(e, cls, "requestDragPermission", "()V")
    host.clip = { set in
        let s = set.map(javaString)
        defer { if let s { jni.pointee.DeleteLocalRef!(env, s) } }
        guard let r = on(view, { jni.pointee.CallStaticObjectMethodA!(env, bridge, clipID, [jvalue(l: s ?? nil)]) }) else { return nil }
        defer { jni.pointee.DeleteLocalRef!(env, r) }
        return swiftString(env, r)
    }
    host.startDrag = { shadow, clip, flags in
        let s = javaString(clip); defer { jni.pointee.DeleteLocalRef!(env, s) }
        return on(view) { jni.pointee.CallStaticBooleanMethodA!(env, bridge, dragID, [jvalue(i: shadow), jvalue(l: s), jvalue(i: flags)]) } != 0
    }
    let nestedScrollID = jni.pointee.GetStaticMethodID!(e, cls, "nestedScroll", "(IFFFFZ)J")
    host.nestedScrollInterop = { kind, x, y, cx, cy, touch in
        let r = on(view) { jni.pointee.CallStaticLongMethodA!(env, bridge, nestedScrollID, [jvalue(i: kind), jvalue(f: x), jvalue(f: y), jvalue(f: cx), jvalue(f: cy), jvalue(z: touch ? 1 : 0)]) }
        return (Float(bitPattern: UInt32(truncatingIfNeeded: r >> 32)), Float(bitPattern: UInt32(truncatingIfNeeded: r)))
    }
    let magnifierID = jni.pointee.GetStaticMethodID!(e, cls, "magnifier", "(I[F)J")
    host.magnifier = { id, v in
        let a = v.isEmpty ? nil : jni.pointee.NewFloatArray!(env, jsize(v.count))
        if let a { jni.pointee.SetFloatArrayRegion!(env, a, 0, jsize(v.count), v) }
        defer { if let a { jni.pointee.DeleteLocalRef!(env, a) } }
        let r = on(view) { jni.pointee.CallStaticLongMethodA!(env, bridge, magnifierID, [jvalue(i: id), jvalue(l: a)]) }
        return CGSize(width: CGFloat(Int32(truncatingIfNeeded: r >> 32)), height: CGFloat(Int32(truncatingIfNeeded: r)))
    }
    let locationID = jni.pointee.GetStaticMethodID!(e, cls, "locationOnScreen", "()J")
    host.locationOnScreen = {
        let r = on(view) { jni.pointee.CallStaticLongMethodA!(env, bridge, locationID, nil) }
        return (Int32(truncatingIfNeeded: r >> 32), Int32(truncatingIfNeeded: r))
    }
    AndroidDrags.requestPermission = { jni.pointee.CallStaticVoidMethodA!(env, bridge, permissionID, nil) }
    host.requestFrame = { var a = jvalue(i: view); jni.pointee.CallStaticVoidMethodA!(env, bridge, requestFrameID, &a) }
    host.watchFrames = { jni.pointee.CallStaticVoidMethodA!(env, bridge, watchFramesID, [jvalue(i: view), jvalue(z: $0 ? 1 : 0)]) }
    host.preferFrameRate = { jni.pointee.CallStaticVoidMethodA!(env, bridge, frameRateID, [jvalue(i: view), jvalue(f: $0)]) }
    if host.onFrame != nil { host.watchFrames(true) }      // asked for while the content was first composed
    host.resendWindowState()
}
nonisolated(unsafe) private var vm: UnsafeMutablePointer<JavaVM?>!
/// Bitmaps are made, read and let go of on any thread, and each thread has its own way into Java.
func onThisThread<T>(_ body: (JNIEnvironment, JNINativeInterface) -> T) -> T {
    var p: UnsafeMutableRawPointer?
    let attached = vm.pointee!.pointee.GetEnv!(vm, &p, jint(JNI_VERSION_1_6)) == JNI_OK
    if attached { let e = p!.assumingMemoryBound(to: JNIEnv?.self); return body(e, e.pointee!.pointee) }
    var e: JNIEnvironment?
    _ = vm.pointee!.pointee.AttachCurrentThread!(vm, &e, nil)
    defer { _ = vm.pointee!.pointee.DetachCurrentThread!(vm) }
    return body(e!, e!.pointee!.pointee)
}
/// A class of the app's, found through the bridge's class loader.
func javaClass(_ e: JNIEnvironment, _ name: String) -> jclass {
    let f = e.pointee!.pointee, c = f.FindClass!(e, "java/lang/Class")!
    let loader = f.CallObjectMethodA!(e, bridge, f.GetMethodID!(e, c, "getClassLoader", "()Ljava/lang/ClassLoader;"), nil)!
    let load = f.GetMethodID!(e, f.FindClass!(e, "java/lang/ClassLoader"), "loadClass", "(Ljava/lang/String;)Ljava/lang/Class;")!
    let u = Array(name.utf16), n = u.withUnsafeBufferPointer { f.NewString!(e, $0.baseAddress, jsize($0.count)) }
    return f.CallObjectMethodA!(e, loader, load, [jvalue(l: n)])!
}
private func connectBitmaps(_ e: JNIEnvironment, _ cls: jclass) {
    let f = e.pointee!.pointee
    _ = f.GetJavaVM!(e, &vm)
    let create = f.GetStaticMethodID!(e, cls, "createImage", "(IIIZ[I)I")!, read = f.GetStaticMethodID!(e, cls, "readImage", "(IIIII)[I")!, free = f.GetStaticMethodID!(e, cls, "freeImage", "(I)V")!
    let decode = f.GetStaticMethodID!(e, cls, "decodeImage", "(I[BLjava/lang/String;III)V")!, resource = f.GetStaticMethodID!(e, cls, "resource", "(Ljava/lang/String;)Ljava/lang/String;")!
    AndroidBitmaps.create = { w, h, c, alpha, pixels in
        onThisThread { e, f in
            let a = pixels.flatMap { p -> jintArray? in let a = f.NewIntArray!(e, jsize(p.count)); f.SetIntArrayRegion!(e, a, 0, jsize(p.count), p); return a }
            defer { if let a { f.DeleteLocalRef!(e, a) } }
            return f.CallStaticIntMethodA!(e, bridge, create, [jvalue(i: w), jvalue(i: h), jvalue(i: c), jvalue(z: alpha ? 1 : 0), jvalue(l: a)])
        }
    }
    let fromBytes = f.GetStaticMethodID!(e, cls, "imageFromBytes", "(Ljava/nio/ByteBuffer;IIZZZ)I")!
    AndroidBitmaps.fromBytes = { b, w, h, f16, alpha, p3 in
        onThisThread { e, f in
            guard let d = f.NewDirectByteBuffer!(e, UnsafeMutableRawPointer(mutating: b.baseAddress!), jlong(b.count)) else { return 0 }
            defer { f.DeleteLocalRef!(e, d) }
            return f.CallStaticIntMethodA!(e, bridge, fromBytes, [jvalue(l: d), jvalue(i: w), jvalue(i: h), jvalue(z: f16 ? 1 : 0), jvalue(z: alpha ? 1 : 0), jvalue(z: p3 ? 1 : 0)])
        }
    }
    AndroidBitmaps.read = { id, x, y, w, h in
        onThisThread { e, f in
            guard let a = f.CallStaticObjectMethodA!(e, bridge, read, [jvalue(i: id), jvalue(i: x), jvalue(i: y), jvalue(i: w), jvalue(i: h)]) else { return [] }
            defer { f.DeleteLocalRef!(e, a) }
            let n = f.GetArrayLength!(e, a)
            return [Int32](unsafeUninitializedCapacity: Int(n)) { b, c in f.GetIntArrayRegion!(e, a, 0, n, b.baseAddress!); c = Int(n) }
        }
    }
    let drawImage = f.GetStaticMethodID!(e, cls, "drawImage", "(I[I)V")!
    androidDrawIntoBitmap = { id, words in
        onThisThread { e, f in
            let a = f.NewIntArray!(e, jsize(words.count)); f.SetIntArrayRegion!(e, a, 0, jsize(words.count), words)
            f.CallStaticVoidMethodA!(e, bridge, drawImage, [jvalue(i: id), jvalue(l: a)])
            f.DeleteLocalRef!(e, a)
        }
    }
    let layerImage = f.GetStaticMethodID!(e, cls, "layerImage", "(III)I")!
    AndroidBitmaps.layer = { id, w, h in
        var image: Int32 = 0
        onThisThread { e, f in image = f.CallStaticIntMethodA!(e, bridge, layerImage, [jvalue(i: id), jvalue(i: w), jvalue(i: h)]) }
        return image
    }
    let prepare = f.GetStaticMethodID!(e, cls, "prepareImage", "(I)V")!
    AndroidBitmaps.prepare = { id in onThisThread { e, f in f.CallStaticVoidMethodA!(e, bridge, prepare, [jvalue(i: id)]) } }
    AndroidBitmaps.free = { id in onThisThread { e, f in f.CallStaticVoidMethodA!(e, bridge, free, [jvalue(i: id)]) } }
    AndroidBitmaps.decode = { request, bytes, uri, width, height, fit in
        onThisThread { e, f in
            let b = bytes.flatMap { d -> jbyteArray? in
                let a = f.NewByteArray!(e, jsize(d.count)); d.withUnsafeBytes { f.SetByteArrayRegion!(e, a, 0, jsize(d.count), $0.bindMemory(to: jbyte.self).baseAddress) }; return a
            }
            let u = uri.flatMap { s -> jstring? in let c = Array(s.utf16); return f.NewString!(e, c, jsize(c.count)) }
            defer { if let b { f.DeleteLocalRef!(e, b) }; if let u { f.DeleteLocalRef!(e, u) } }
            f.CallStaticVoidMethodA!(e, bridge, decode, [jvalue(i: request), jvalue(l: b), jvalue(l: u), jvalue(i: width), jvalue(i: height), jvalue(i: fit)])
        }
    }
    let decodeNow = f.GetStaticMethodID!(e, cls, "decodeImageNow", "([B)[I")!
    AndroidBitmaps.decodeNow = { bytes in
        onThisThread { e, f in
            let b = f.NewByteArray!(e, jsize(bytes.count))
            bytes.withUnsafeBytes { f.SetByteArrayRegion!(e, b, 0, jsize(bytes.count), $0.bindMemory(to: jbyte.self).baseAddress) }
            defer { f.DeleteLocalRef!(e, b) }
            guard let a = f.CallStaticObjectMethodA!(e, bridge, decodeNow, [jvalue(l: b)]) else { return [] }
            defer { f.DeleteLocalRef!(e, a) }
            let n = f.GetArrayLength!(e, a)
            return [Int32](unsafeUninitializedCapacity: Int(n)) { b, c in f.GetIntArrayRegion!(e, a, 0, n, b.baseAddress!); c = Int(n) }
        }
    }
    AndroidBitmaps.resource = { name in
        onThisThread { e, f in
            let c = Array(name.utf16), n = f.NewString!(e, c, jsize(c.count))
            defer { f.DeleteLocalRef!(e, n) }
            guard let r = f.CallStaticObjectMethodA!(e, bridge, resource, [jvalue(l: n)]) else { return "" }
            defer { f.DeleteLocalRef!(e, r) }
            return swiftString(e, r)
        }
    }
}
/// `id` is 0 when the picture couldn't be read.
@_cdecl("Java_dev_swiftmultiplatform_Bridge_imageDecoded")
public func imageDecoded(_ e: JNIEnvironment, _ cls: jclass, _ request: jint, _ id: jint, _ w: jint, _ h: jint, _ look: jint) {
    MainActor.assumeIsolated { AndroidBitmaps.decoded(request, id == 0 ? nil : ImageBitmap(id: id, width: w, height: h, look: look)) }
}
@_cdecl("Java_dev_swiftmultiplatform_Bridge_rootLayer")
public func rootLayer(_ e: JNIEnvironment, _ cls: jclass) -> jint { host.rootLayerID }

nonisolated(unsafe) private var pending: [Int32] = []
/// Words written, 0 when nothing changed, or -n when the buffer needs n words (call `copy` next).
@_cdecl("Java_dev_swiftmultiplatform_Bridge_frame")
public func frame(_ e: JNIEnvironment, _ cls: jclass, _ buffer: jobject, _ nanos: jlong) -> jint {
    guard let out = host.frame(nanos: nanos) else { return 0 }
    pending = out
    return copy(e, cls, buffer)
}
@_cdecl("Java_dev_swiftmultiplatform_Bridge_untold")
public func untold(_ e: JNIEnvironment, _ cls: jclass, _ buffer: jobject) -> jint {
    pending = host.untold; host.untold = []
    return pending.isEmpty ? 0 : copy(e, cls, buffer)
}
@_cdecl("Java_dev_swiftmultiplatform_Bridge_copy")
public func copy(_ e: JNIEnvironment, _ cls: jclass, _ buffer: jobject) -> jint {
    if Int(jni.pointee.GetDirectBufferCapacity!(e, buffer)) < pending.count * 4 { return -jint(pending.count) }
    let p = jni.pointee.GetDirectBufferAddress!(e, buffer)!
    pending.withUnsafeBytes { p.copyMemory(from: $0.baseAddress!, byteCount: $0.count) }
    let n = jint(pending.count)
    pending = []      // it shares the writer's storage, which the next frame would otherwise have to copy
    return n
}
/// The semantics tree. Same return value as `frame`.
@_cdecl("Java_dev_swiftmultiplatform_Bridge_semantics")
public func semantics(_ e: JNIEnvironment, _ cls: jclass, _ buffer: jobject) -> jint { pending = host.semanticsWords(); return copy(e, cls, buffer) }
@_cdecl("Java_dev_swiftmultiplatform_Bridge_semanticsAction")
public func semanticsAction(_ e: JNIEnvironment, _ cls: jclass, _ id: jint, _ action: jint, _ x: jfloat, _ y: jfloat, _ text: jstring?) -> jboolean {
    let s = text.map { swiftString(e, $0) }
    return MainActor.assumeIsolated { host.performSemantics(id, action, x, y, s) } ? 1 : 0
}
@_cdecl("Java_dev_swiftmultiplatform_Bridge_semanticsOutline")
public func semanticsOutline(_ e: JNIEnvironment, _ cls: jclass, _ id: jint) -> jfloatArray? {
    let words = MainActor.assumeIsolated { host.semanticsOutline(id) }
    guard !words.isEmpty, let a = jni.pointee.NewFloatArray!(e, jsize(words.count)) else { return nil }
    jni.pointee.SetFloatArrayRegion!(e, a, 0, jsize(words.count), words)
    return a
}
@_cdecl("Java_dev_swiftmultiplatform_Bridge_scrollCaptureTarget")
public func scrollCaptureTarget(_ e: JNIEnvironment, _ cls: jclass) -> jintArray? {
    let words = MainActor.assumeIsolated { host.scrollCaptureTarget() }
    guard !words.isEmpty, let a = jni.pointee.NewIntArray!(e, jsize(words.count)) else { return nil }
    jni.pointee.SetIntArrayRegion!(e, a, 0, jsize(words.count), words)
    return a
}
@_cdecl("Java_dev_swiftmultiplatform_Bridge_scrollCaptureSession")
public func scrollCaptureSession(_ e: JNIEnvironment, _ cls: jclass, _ active: jboolean) { host?.scrollCaptureSession(active != 0) }
@_cdecl("Java_dev_swiftmultiplatform_Bridge_scrollCaptureBy")
public func scrollCaptureBy(_ e: JNIEnvironment, _ cls: jclass, _ delta: jfloat) { host?.scrollCaptureBy(delta) }
@_cdecl("Java_dev_swiftmultiplatform_Bridge_scrollCaptureConsumed")
public func scrollCaptureConsumed(_ e: JNIEnvironment, _ cls: jclass) -> jfloat { host?.scrollCaptureConsumed() ?? 0 }
@_cdecl("Java_dev_swiftmultiplatform_Bridge_contentCaptureEnabled")
public func contentCaptureEnabled(_ e: JNIEnvironment, _ cls: jclass) -> jboolean { ContentCaptureManager.isEnabled ? 1 : 0 }
@_cdecl("Java_dev_swiftmultiplatform_Bridge_contentVersion")
public func contentVersion(_ e: JNIEnvironment, _ cls: jclass) -> jint { host?.contentVersion ?? 0 }
@_cdecl("Java_dev_swiftmultiplatform_Bridge_semanticsVersion")
public func semanticsVersion(_ e: JNIEnvironment, _ cls: jclass) -> jint { jint(truncatingIfNeeded: LayoutNode.semanticsChanges) }
#if os(Android)   // Android only
/// The request and the receiver of the node's `credentialRequest`.
@_cdecl("Java_dev_swiftmultiplatform_Bridge_credentialRequest")
public func credentialRequest(_ e: JNIEnvironment, _ cls: jclass, _ id: jint) -> jobjectArray? {
    let f = jni.pointee
    guard let data = MainActor.assumeIsolated({ host.credentialRequest(id) }), let type = f.FindClass!(e, "java/lang/Object"),
          let out = f.NewObjectArray!(e, 2, type, nil) else { return nil }
    f.SetObjectArrayElement!(e, out, 0, data.request.ref)
    f.SetObjectArrayElement!(e, out, 1, data.callback.ref)
    return out
}
#endif
@_cdecl("Java_dev_swiftmultiplatform_Bridge_clearFocus")
public func clearFocus(_ e: JNIEnvironment, _ cls: jclass) { host.clearFocus() }
/// One InputConnection call on the focused field; the numbers are StatelessInputConnection's.
@_cdecl("Java_dev_swiftmultiplatform_Bridge_textToolbarAction")
public func textToolbarAction(_ e: JNIEnvironment, _ cls: jclass, _ item: jint) { (host.textToolbar as? AndroidTextToolbar)?.chose(Int(item)) }
@_cdecl("Java_dev_swiftmultiplatform_Bridge_imeEdit")
public func imeEdit(_ e: JNIEnvironment, _ cls: jclass, _ op: jint, _ a: jint, _ b: jint, _ text: jstring?) -> jboolean {
    guard host != nil, let c = host.inputConnection ?? host.textField.map({ TextFieldInputConnection($0) as any InputConnection }) else { return 0 }
    let a = Int(a), b = Int(b), s = text.map { swiftString(e, $0) } ?? ""
    switch op {
    case 12: host.textField?.nextComposingStyles = ComposingStyles.decode(s)
    case 1: _ = c.commitText(s, a); host.textField?.committedByKeyboard(suggestion: b != 0)
    case 2: _ = c.setComposingRegion(a, b)
    case 3: _ = c.setComposingText(s, a); host.textField?.committedByKeyboard(suggestion: b != 0)
    case 4: _ = c.deleteSurroundingText(a, b)
    case 5: _ = c.deleteSurroundingTextInCodePoints(a, b)
    case 6: _ = c.setSelection(a, b)
    case 7: _ = c.finishComposingText()
    case 8: return c.beginBatchEdit() ? 1 : 0
    case 9: return c.endBatchEdit() ? 1 : 0
    case 10: c.closeConnection()
    default: _ = c.performEditorAction(op == 11 ? a : 0)
    }
    return 1
}
/// A handwriting gesture on the focused field: its kind (HandwritingGestureData.Kind), granularity (1 character, 2 word) and
/// how many numbers of the areas are in the shared buffer (floats, the view's pixels). The result for a gesture, 1 or 0 for a
/// preview; with kind -1 the preview goes.
@_cdecl("Java_dev_swiftmultiplatform_Bridge_handwriting")
public func handwriting(_ e: JNIEnvironment, _ cls: jclass, _ kind: jint, _ granularity: jint, _ count: jint, _ preview: jboolean,
                        _ text: jstring, _ fallback: jstring?) -> jint {
    guard host != nil, let f = host.textField else { return 0 }
    guard let kind = HandwritingGestureData.Kind(rawValue: Int(kind)) else { f.clearGesturePreview(); return 0 }
    let areas = (0..<Int(count)).map { CGFloat(Float(bitPattern: UInt32(bitPattern: textBuffer[$0]))) / textScale }
    let g = HandwritingGestureData(kind: kind, granularity: granularity == 2 ? .Word : .Character, areas: areas,
                                   text: swiftString(e, text), fallbackText: fallback.map { swiftString(e, $0) })
    if preview != 0 { return f.previewHandwritingGesture(g) ? 1 : 0 }
    return jint(f.performHandwritingGesture(g).rawValue)
}
/// `imeField(0)`'s UTF-16 units from `from` up to `to`, so that a keyboard's look at the cursor doesn't copy a long text.
@_cdecl("Java_dev_swiftmultiplatform_Bridge_imeSlice")
public func imeSlice(_ e: JNIEnvironment, _ cls: jclass, _ from: jint, _ to: jint) -> jstring? {
    guard host != nil else { return nil }
    let shown = host.textField.map { host.inputConnection?.text ?? $0.keyboardText } ?? host.inputConnection?.text ?? host.selectedInContainer
    guard let units = shown?.utf16 else { return nil }
    let count = units.count, a = min(max(Int(from), 0), count), b = min(max(Int(to), a), count)
    let start = units.index(units.startIndex, offsetBy: a)
    let part = Array(units[start..<units.index(start, offsetBy: b - a)])
    return part.withUnsafeBufferPointer { jni.pointee.NewString!(e, $0.baseAddress, jsize($0.count)) }
}

/// 0: the text as shown. 1: selection and options into the shared buffer. 2: the text itself, for autofill. 3: the app's own menu items.
/// 4: EditorInfo's strings. 6: the toolbar's "min max<TAB>text" for other apps and the classifier. Null when no field is focused.
@_cdecl("Java_dev_swiftmultiplatform_Bridge_imeField")
public func imeField(_ e: JNIEnvironment, _ cls: jclass, _ what: jint) -> jstring? {
    guard host != nil else { return nil }
    if what == 3 { return javaString(host.extraMenuItems) }
    // The languages the text classifier is asked with: the field's text's, else the user's.
    if what == 5 { return javaString((host.textField?.textLocales ?? LocaleList.current).tags.joined(separator: ",")) }
    if what == 6 { return (host.textField?.ui.menuText).flatMap { javaString($0) } }
    // An app's own editor: the connection is all there is.
    if host.textField == nil, let c = host.inputConnection {
        if what == 1 { let r = c.selection; for (i, v) in [r.min, r.max, r.start, r.end, 0, 0, 0, 1, 0].enumerated() { textBuffer[i] = Int32(v) } }
        return javaString(what == 0 || what == 2 ? c.text : "")
    }
    guard let f = host.textField else {
        guard let s = host.selectedInContainer else { return nil }
        if what == 1 { let n = Int32(s.utf16.count); for (i, v) in [0, n, 0, n, 0, 0, 0, 0, 0].enumerated() { textBuffer[i] = v } }
        return javaString(what == 0 ? s : "")
    }
    if what == 0 { return javaString(host.inputConnection?.text ?? f.keyboardText) }
    if what == 1 {
        for (i, v) in f.describe().enumerated() { textBuffer[i] = v }
        // A wrapper around the connection may answer with another selection.
        if let c = host.inputConnection, !(c is TextFieldInputConnection) {
            let r = c.selection
            textBuffer[0] = Int32(r.min); textBuffer[1] = Int32(r.max); textBuffer[2] = Int32(r.start); textBuffer[3] = Int32(r.end)
        }
    }
    if what == 2 { return javaString(f.state.text) }
    if what == 4 { return javaString(f.editorStrings()) }
    return javaString("")
}
/// What a CursorAnchorInfo is built from, into the shared buffer; returns how many words.
@_cdecl("Java_dev_swiftmultiplatform_Bridge_cursorAnchor")
public func cursorAnchor(_ e: JNIEnvironment, _ cls: jclass) -> jint {
    guard host != nil, let f = host.textField else { return 0 }
    let words = f.cursorAnchorWords()
    for (i, v) in words.enumerated() { textBuffer[i] = v }
    return jint(words.count)
}
/// InputConnection.commitContent: a picture or other content from the keyboard, as ClipDatas' string.
@_cdecl("Java_dev_swiftmultiplatform_Bridge_commitContent")
public func commitContent(_ e: JNIEnvironment, _ cls: jclass, _ clip: jstring, _ linkUri: jstring?, _ extras: jstring) -> jboolean {
    let encoded = swiftString(e, clip), link = linkUri.map { swiftString(e, $0) }, words = swiftString(e, extras).components(separatedBy: "\0")
    var named: [String: String] = [:]
    for i in stride(from: 0, to: words.count - 1, by: 2) { named[words[i]] = words[i + 1] }
    guard host != nil, let f = host.textField, let data = ClipData(encoded: encoded) else { return 0 }
    return f.commitContent(data, PlatformTransferableContent(linkUri: link, extras: named)) ? 1 : 0
}
@_cdecl("Java_dev_swiftmultiplatform_Bridge_suggested")
public func suggested(_ e: JNIEnvironment, _ cls: jclass, _ a: jint, _ b: jint) { host.suggested(Int(a), Int(b)) }
/// Which input session there is for the keyboard, 0 for none.
@_cdecl("Java_dev_swiftmultiplatform_Bridge_inputSession")
public func inputSession(_ e: JNIEnvironment, _ cls: jclass) -> jint { host?.inputSession ?? 0 }
/// The session's request makes its connection: inputType, imeOptions and the initial selection come and go in the first
/// four words of the shared buffer, privateImeOptions as the string.
@_cdecl("Java_dev_swiftmultiplatform_Bridge_createInputConnection")
public func createInputConnection(_ e: JNIEnvironment, _ cls: jclass, _ privateImeOptions: jstring) -> jstring? {
    guard host != nil, let request = host.inputRequest else { return nil }
    let info = EditorInfo(), options = swiftString(e, privateImeOptions)
    info.inputType = Int(textBuffer[0]); info.imeOptions = Int(textBuffer[1])
    info.initialSelStart = Int(textBuffer[2]); info.initialSelEnd = Int(textBuffer[3])
    info.privateImeOptions = options.isEmpty ? nil : options
    host.inputConnection = request.createInputConnection(info)
    textBuffer[0] = Int32(truncatingIfNeeded: info.inputType); textBuffer[1] = Int32(truncatingIfNeeded: info.imeOptions)
    textBuffer[2] = Int32(info.initialSelStart); textBuffer[3] = Int32(info.initialSelEnd)
    return javaString(info.privateImeOptions ?? "")
}
@_cdecl("Java_dev_swiftmultiplatform_Bridge_fieldId")
public func fieldId(_ e: JNIEnvironment, _ cls: jclass) -> jint { host?.textField?.id ?? 0 }
@_cdecl("Java_dev_swiftmultiplatform_Bridge_key")
public func key(_ e: JNIEnvironment, _ cls: jclass, _ code: jint, _ meta: jint, _ unicode: jint, _ down: jboolean) -> jboolean { host?.key(code, meta: meta, unicode: UInt32(max(0, unicode)), down: down != 0) == true ? 1 : 0 }
/// A finger on a handle: 0 the cursor's, 1 the start of the selection, 2 its end. Positions on the screen.
@_cdecl("Java_dev_swiftmultiplatform_Bridge_handleTouch")
public func handleTouch(_ e: JNIEnvironment, _ cls: jclass, _ which: jint, _ action: jint, _ x: jfloat, _ y: jfloat, _ slop: jfloat) { MainActor.assumeIsolated { host.handleTouch(which, action, xPx: x, yPx: y, slopPx: slop) } }
@_cdecl("Java_dev_swiftmultiplatform_Bridge_menu")
public func menu(_ e: JNIEnvironment, _ cls: jclass, _ item: jint) { host.menu(item) }
@_cdecl("Java_dev_swiftmultiplatform_Bridge_magnifierWidth")
public func magnifierWidth(_ e: JNIEnvironment, _ cls: jclass, _ px: jint) { host.magnifierWidth(px) }
/// Android's MotionEvent: five words a finger in the shared buffer (id, x, y, pressure, tool type).
@_cdecl("Java_dev_swiftmultiplatform_Bridge_touch")
public func touch(_ e: JNIEnvironment, _ cls: jclass, _ action: jint, _ changed: jint, _ count: jint, _ t: jlong) -> jint {
    guard host != nil, let action = AndroidTouch(rawValue: action) else { return 0 }
    func f(_ i: Int) -> Float { Float(bitPattern: UInt32(bitPattern: textBuffer[i])) }
    var fingers = (0..<Int(count)).map { k -> AndroidFinger in
        let o = k * 5, tool = textBuffer[o + 4]
        return AndroidFinger(id: Int64(textBuffer[o]), x: f(o + 1), y: f(o + 2), pressure: f(o + 3), type: [1: .touch, 2: .stylus, 3: .mouse, 4: .eraser][tool] ?? .unknown,
                             pointerId: textBuffer[Int(count) * 5 + 4 + k])
    }
    // The samples MotionEvent batched into this one: how many, then for each how long before and every finger's place.
    var at = Int(count) * 6 + 4
    for _ in 0..<Int(textBuffer[at]) {
        let time = t - Int64(textBuffer[at + 1])
        for k in fingers.indices { fingers[k].history.append((time, f(at + 2 + k * 2), f(at + 3 + k * 2))) }
        at += 1 + Int(count) * 2
    }
    host.mouseButtons = fingers.first?.type == .mouse ? Int(textBuffer[Int(count) * 5]) & 31 : 0
    host.touchMeta = textBuffer[Int(count) * 5 + 1]
    host.handwritingSlopPx = CGFloat(Float(bitPattern: UInt32(bitPattern: textBuffer[Int(count) * 5 + 2])))
    PointerEvent.currentClassification = Int(textBuffer[Int(count) * 5 + 3])
    defer { PointerEvent.currentClassification = 0 }
    return MainActor.assumeIsolated { host.touch(action, changed: Int64(changed), fingers, uptimeMs: t); return (host.takesTouches ? 1 : 0) | (host.keepsTouches ? 2 : 0) }
}
/// MotionEvent from a touch navigation device: four words a finger in the shared buffer (id, x, y, pressure).
@_cdecl("Java_dev_swiftmultiplatform_Bridge_indirect")
public func indirect(_ e: JNIEnvironment, _ cls: jclass, _ action: jint, _ changed: jint, _ count: jint, _ t: jlong, _ axis: jint) -> jboolean {
    guard host != nil else { return 0 }
    func f(_ i: Int) -> CGFloat { CGFloat(Float(bitPattern: UInt32(bitPattern: textBuffer[i]))) }
    let fingers = (0..<Int(count)).map { k in (id: Int(textBuffer[k * 4]), position: CGPoint(x: f(k * 4 + 1), y: f(k * 4 + 2)), pressure: f(k * 4 + 3)) }
    // Behind the fingers: how many earlier samples came with the event, then for each its age and every finger's position.
    let at = Int(count) * 4, each = 1 + Int(count) * 2
    let history = (0..<Int(textBuffer[at])).map { j -> (uptime: Int64, positions: [CGPoint]) in
        let o = at + 1 + j * each
        return (t - Int64(textBuffer[o]), (0..<Int(count)).map { CGPoint(x: f(o + 1 + $0 * 2), y: f(o + 2 + $0 * 2)) })
    }
    return MainActor.assumeIsolated { host.indirect(action, changed: Int(changed), fingers, uptimeMs: t, axis: axis, history: history) ? 1 : 0 }
}
@_cdecl("Java_dev_swiftmultiplatform_Bridge_moveFocus")
public func moveFocus(_ e: JNIEnvironment, _ cls: jclass, _ forward: jboolean) { MainActor.assumeIsolated { host?.moveFocus(forward: forward != 0) } }
@_cdecl("Java_dev_swiftmultiplatform_Bridge_trackpad")
public func trackpad(_ e: JNIEnvironment, _ cls: jclass, _ phase: jint, _ x: jfloat, _ y: jfloat, _ panX: jfloat, _ panY: jfloat, _ scale: jfloat, _ t: jlong) -> jboolean {
    MainActor.assumeIsolated { host?.trackpad(phase, xPx: x, yPx: y, panX: panX, panY: panY, scale: scale, uptimeMs: t) == true ? 1 : 0 }
}
@_cdecl("Java_dev_swiftmultiplatform_Bridge_mouse")
public func mouse(_ e: JNIEnvironment, _ cls: jclass, _ kind: jint, _ x: jfloat, _ y: jfloat, _ h: jfloat, _ v: jfloat, _ hf: jfloat, _ vf: jfloat) -> jboolean {
    MainActor.assumeIsolated { host?.mouse(kind, xPx: x, yPx: y, h: h, v: v, hf: hf, vf: vf) == true ? 1 : 0 }
}
/// A DragEvent of the view; `clip` as in ClipData.encoded.
@_cdecl("Java_dev_swiftmultiplatform_Bridge_drag")
public func drag(_ e: JNIEnvironment, _ cls: jclass, _ action: jint, _ x: jfloat, _ y: jfloat, _ clip: jstring?, _ local: jboolean) -> jboolean {
    let c = clip.flatMap { ClipData(encoded: swiftString(e, $0)) }
    return MainActor.assumeIsolated {
        guard let host else { return 0 }
        return host.androidDragAndDropManager.onDrag(action, CGPoint(x: CGFloat(x) / host.scale, y: CGFloat(y) / host.scale), c, local: local != 0) ? 1 : 0
    }
}
@_cdecl("Java_dev_swiftmultiplatform_Bridge_pointerIcon")
public func pointerIcon(_ e: JNIEnvironment, _ cls: jclass, _ x: jfloat, _ y: jfloat, _ stylus: jboolean) -> jint { MainActor.assumeIsolated { host?.pointerIconCode(xPx: x, yPx: y, stylus: stylus != 0) ?? 0 } }
@_cdecl("Java_dev_swiftmultiplatform_Bridge_fontFace")
public func fontFace(_ e: JNIEnvironment, _ cls: jclass, _ code: jint) -> jstring? { FontFaces.spec(Int(code)).flatMap(javaString) }
@_cdecl("Java_dev_swiftmultiplatform_Bridge_fontLoaded")
public func fontLoaded(_ e: JNIEnvironment, _ cls: jclass, _ id: jint, _ failure: jstring?) {
    let reason = failure.map { swiftString(e, $0) }
    MainActor.assumeIsolated { AndroidFontRequests.answered(Int(id), reason) }
}
@_cdecl("Java_dev_swiftmultiplatform_Bridge_emojiState")
public func emojiState(_ e: JNIEnvironment, _ cls: jclass, _ loaded: jboolean) {
    MainActor.assumeIsolated { EmojiCompatStatus.answered(loaded != 0) }
}
@_cdecl("Java_dev_swiftmultiplatform_Bridge_update")
public func update(_ e: JNIEnvironment, _ cls: jclass) { let w = readWindow(); host?.update(w) }
@_cdecl("Java_dev_swiftmultiplatform_Bridge_measure")
public func measureContent(_ e: JNIEnvironment, _ cls: jclass, _ minW: jint, _ maxW: jint, _ minH: jint, _ maxH: jint) -> jlong {
    MainActor.assumeIsolated {
        // A view whose content was let go can still be laid out by Android.
        let size = host?.measure(minW: minW, maxW: maxW, minH: minH, maxH: maxH) ?? (minW, minH)
        return jlong(size.0) << 32 | jlong(UInt32(bitPattern: size.1))
    }
}
@_cdecl("Java_dev_swiftmultiplatform_Bridge_enterFocus")
public func enterFocus(_ e: JNIEnvironment, _ cls: jclass, _ direction: jint, _ hasRect: jboolean, _ l: jint, _ t: jint, _ r: jint, _ b: jint) {
    let rect = hasRect != 0 ? CGRect(x: CGFloat(l), y: CGFloat(t), width: CGFloat(r - l), height: CGFloat(b - t)) : nil
    MainActor.assumeIsolated { host?.enterFocus(direction, from: rect) }
}
@_cdecl("Java_dev_swiftmultiplatform_Bridge_moveFocusFromView")
public func moveFocusFromView(_ e: JNIEnvironment, _ cls: jclass, _ direction: jint, _ hasOther: jboolean, _ fl: jint, _ ft: jint, _ fr: jint, _ fb: jint,
                              _ ol: jint, _ ot: jint, _ or: jint, _ ob: jint) -> jboolean {
    func rect(_ l: jint, _ t: jint, _ r: jint, _ b: jint) -> CGRect { CGRect(x: CGFloat(l), y: CGFloat(t), width: CGFloat(r - l), height: CGFloat(b - t)) }
    let focused = fr > fl && fb > ft ? rect(fl, ft, fr, fb) : nil, other = hasOther != 0 ? rect(ol, ot, or, ob) : nil
    return MainActor.assumeIsolated { host?.moveFocusFromView(direction, focused: focused, other: other) == true ? 1 : 0 }
}
@_cdecl("Java_dev_swiftmultiplatform_Bridge_searchFocusFromView")
public func searchFocusFromView(_ e: JNIEnvironment, _ cls: jclass, _ direction: jint, _ hasOther: jboolean, _ fl: jint, _ ft: jint, _ fr: jint, _ fb: jint,
                                _ ol: jint, _ ot: jint, _ or: jint, _ ob: jint) -> jint {
    func rect(_ l: jint, _ t: jint, _ r: jint, _ b: jint) -> CGRect { CGRect(x: CGFloat(l), y: CGFloat(t), width: CGFloat(r - l), height: CGFloat(b - t)) }
    let focused = fr > fl && fb > ft ? rect(fl, ft, fr, fb) : nil, other = hasOther != 0 ? rect(ol, ot, or, ob) : nil
    return MainActor.assumeIsolated { (host?.searchFocusFromView(direction, focused: focused, other: other) ?? .nothing).rawValue }
}
@_cdecl("Java_dev_swiftmultiplatform_Bridge_insets")
public func insets(_ e: JNIEnvironment, _ cls: jclass) { host?.updateInsets(textBuffer) }
@_cdecl("Java_dev_swiftmultiplatform_Bridge_dialogInsets")
public func dialogInsets(_ e: JNIEnvironment, _ cls: jclass) { host?.updateDialogInsets(textBuffer) }
@_cdecl("Java_dev_swiftmultiplatform_Bridge_lifecycle")
public func lifecycle(_ e: JNIEnvironment, _ cls: jclass, _ to: jint) { host?.moveLifecycle(to) }
@_cdecl("Java_dev_swiftmultiplatform_Bridge_save")
public func save(_ e: JNIEnvironment, _ cls: jclass) -> jbyteArray? {
    guard let b = host?.save(), let a = jni.pointee.NewByteArray!(e, jsize(b.count)) else { return nil }
    b.withUnsafeBytes { jni.pointee.SetByteArrayRegion!(e, a, 0, jsize(b.count), $0.bindMemory(to: jbyte.self).baseAddress) }
    return a
}
@_cdecl("Java_dev_swiftmultiplatform_Bridge_trimMemory")
public func trimMemory(_ e: JNIEnvironment, _ cls: jclass) { host?.trimMemory() }
@_cdecl("Java_dev_swiftmultiplatform_Bridge_positionChanged")
public func positionChanged(_ e: JNIEnvironment, _ cls: jclass, _ wx: jint, _ wy: jint, _ sx: jint, _ sy: jint, _ w: jint, _ h: jint,
                            _ a: jfloat, _ b: jfloat, _ c: jfloat, _ d: jfloat) {
    host?.positionChanged(windowX: wx, windowY: wy, screenX: sx, screenY: sy, windowWidth: w, windowHeight: h,
                          transform: CGAffineTransform(a: CGFloat(a), b: CGFloat(b), c: CGFloat(c), d: CGFloat(d), tx: 0, ty: 0))
}
@_cdecl("Java_dev_swiftmultiplatform_Bridge_showLayoutBounds")
public func showLayoutBounds(_ e: JNIEnvironment, _ cls: jclass, _ on: jboolean) { host?.showLayoutBounds = on != 0 }
@_cdecl("Java_dev_swiftmultiplatform_Bridge_stop")
public func stop(_ e: JNIEnvironment, _ cls: jclass) { host?.dispose() }
@_cdecl("Java_dev_swiftmultiplatform_Bridge_canGoBack")
public func canGoBack(_ e: JNIEnvironment, _ cls: jclass) -> jboolean { host?.canGoBack == true ? 1 : 0 }
private func backEvent(_ x: jfloat, _ y: jfloat, _ progress: jfloat, _ edge: jint) -> BackEventCompat { BackEventCompat(touchX: x, touchY: y, progress: progress, swipeEdge: Int(edge)) }
@_cdecl("Java_dev_swiftmultiplatform_Bridge_backStarted")
public func backStarted(_ e: JNIEnvironment, _ cls: jclass, _ x: jfloat, _ y: jfloat, _ progress: jfloat, _ edge: jint) { host?.startBack(backEvent(x, y, progress, edge)) }
@_cdecl("Java_dev_swiftmultiplatform_Bridge_backProgressed")
public func backProgressed(_ e: JNIEnvironment, _ cls: jclass, _ x: jfloat, _ y: jfloat, _ progress: jfloat, _ edge: jint) { host?.progressBack(backEvent(x, y, progress, edge)) }
@_cdecl("Java_dev_swiftmultiplatform_Bridge_backCancelled")
public func backCancelled(_ e: JNIEnvironment, _ cls: jclass) { host?.cancelBack() }
@_cdecl("Java_dev_swiftmultiplatform_Bridge_overlayArea")
public func overlayArea(_ e: JNIEnvironment, _ cls: jclass, _ x: jint, _ y: jint, _ w: jint, _ h: jint, _ visibleW: jint, _ visibleH: jint,
                        _ l: jint, _ t: jint, _ r: jint, _ b: jint) {
    host?.setOverlayArea(x: x, y: y, width: w, height: h, visibleWidth: visibleW, visibleHeight: visibleH, left: l, top: t, right: r, bottom: b)
}
@_cdecl("Java_dev_swiftmultiplatform_Bridge_touchedBeyondWindows")
public func touchedBeyondWindows(_ e: JNIEnvironment, _ cls: jclass) { MainActor.assumeIsolated { host?.touchedBeyondWindows() } }
@_cdecl("Java_dev_swiftmultiplatform_Bridge_hasDialog")
public func hasDialog(_ e: JNIEnvironment, _ cls: jclass) -> jboolean { host?.hasDialog == true ? 1 : 0 }
@_cdecl("Java_dev_swiftmultiplatform_Bridge_goBack")
public func goBack(_ e: JNIEnvironment, _ cls: jclass) -> jboolean { host?.goBack() == true ? 1 : 0 }
/// 1 composable bodies recomposed, 2 layers recorded, 3 properties written, 4-6 last recompose/layout/record in µs, 7 texts measured.
@_cdecl("Java_dev_swiftmultiplatform_Bridge_stat")
public func stat(_ e: JNIEnvironment, _ cls: jclass, _ i: jint) -> jint {
    switch i {
    case 1: return jint(Composer.recomposedBodies)
    case 2: return jint(host.recordedLayers)
    case 3: return jint(host.changedProperties)
    case 4: return jint(host.recomposeMs * 1000)
    case 5: return jint(host.layoutMs * 1000)
    case 6: return jint(host.recordMs * 1000)
    default: return jint(TextLayouter.shared.misses)
    }
}
@_cdecl("Java_dev_swiftmultiplatform_Bridge_frameShown")
public func frameShown(_ e: JNIEnvironment, _ cls: jclass, _ vsync: jlong, _ total: jlong, _ gpu: jlong, _ deadline: jlong, _ hz: jfloat) {
    host?.frameShown(vsync: vsync, total: total, gpu: gpu, deadline: deadline, hz: hz)
}
@_cdecl("Java_dev_swiftmultiplatform_Bridge_sendOutputToLog")
public func outputToLog(_ e: JNIEnvironment, _ cls: jclass) { sendOutputToLog() }
#endif
