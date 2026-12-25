/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if os(Android)
import Android
import SwiftMultiplatformFoundation

/// What Swift asks Kotlin about embedded views (Bridge.kt).
enum AndroidViews {
    private struct IDs { let add, remove, measure, touch, save, restore, activity: jmethodID }
    nonisolated(unsafe) private static let ids = onThisThread { e, f in
        func id(_ n: String, _ s: String) -> jmethodID { f.GetStaticMethodID!(e, bridge, n, s)! }
        return IDs(add: id("addView", "(ILandroid/view/View;)V"), remove: id("removeView", "(I)V"), measure: id("measureView", "(IIIII)J"), touch: id("touchView", "(IZ)Z"),
                   save: id("saveView", "(I)[B"), restore: id("restoreView", "(Landroid/view/View;[B)V"), activity: id("activity", "()Landroid/content/Context;"))
    }
    static func add(_ id: Int32, _ v: JavaObject) { onThisThread { e, f in f.CallStaticVoidMethodA!(e, bridge, ids.add, [jvalue(i: id), jvalue(l: v.ref)]) } }
    static func remove(_ id: Int32) { onThisThread { e, f in f.CallStaticVoidMethodA!(e, bridge, ids.remove, [jvalue(i: id)]) } }
    static func measure(_ id: Int32, _ minW: Int32, _ maxW: Int32, _ minH: Int32, _ maxH: Int32) -> (Int32, Int32) {
        let r = onThisThread { e, f in f.CallStaticLongMethodA!(e, bridge, ids.measure, [jvalue(i: id), jvalue(i: minW), jvalue(i: maxW), jvalue(i: minH), jvalue(i: maxH)]) }
        return (Int32(truncatingIfNeeded: r >> 32), Int32(truncatingIfNeeded: r))
    }
    static func touch(_ id: Int32, _ cancel: Bool) -> Bool { onThisThread { e, f in f.CallStaticBooleanMethodA!(e, bridge, ids.touch, [jvalue(i: id), jvalue(z: cancel ? 1 : 0)]) != 0 } }
    static func activity() -> JavaObject { onThisThread { e, f in JavaObject(e, local: f.CallStaticObjectMethodA!(e, bridge, ids.activity, nil)!) } }

    // The view's own state, as text: what `rememberSaveable` can write.
    static func save(_ id: Int32) -> String? {
        onThisThread { e, f in
            guard let a = f.CallStaticObjectMethodA!(e, bridge, ids.save, [jvalue(i: id)]) else { return nil }
            defer { f.DeleteLocalRef!(e, a) }
            let n = f.GetArrayLength!(e, a)
            let bytes = [UInt8](unsafeUninitializedCapacity: Int(n)) { b, c in b.withMemoryRebound(to: jbyte.self) { f.GetByteArrayRegion!(e, a, 0, n, $0.baseAddress!) }; c = Int(n) }
            return String(decoding: bytes.flatMap { [97 + $0 >> 4, 97 + $0 & 15] }, as: UTF8.self)
        }
    }
    static func restore(_ v: JavaObject, _ s: String) {
        let u = Array(s.utf8), bytes = stride(from: 0, to: u.count - 1, by: 2).map { jbyte(bitPattern: (u[$0] - 97) << 4 | (u[$0 + 1] - 97)) }
        guard !bytes.isEmpty else { return }
        onThisThread { e, f in
            let a = f.NewByteArray!(e, jsize(bytes.count))
            f.SetByteArrayRegion!(e, a, 0, jsize(bytes.count), bytes)
            f.CallStaticVoidMethodA!(e, bridge, ids.restore, [jvalue(l: v.ref), jvalue(l: a)])
            if let a { f.DeleteLocalRef!(e, a) }
        }
    }
}
func javaActivity() -> JavaObject { AndroidViews.activity() }

@_cdecl("Java_dev_swiftmultiplatform_Bridge_viewWantsLayout")
public func viewWantsLayout(_ e: JNIEnvironment, _ cls: jclass, _ id: jint) { ViewFactoryHolder.all[id]?.value?.node?.invalidateMeasurement(); ComposeView.current?.requestFrame() }
@_cdecl("Java_dev_swiftmultiplatform_Bridge_viewDisallowsIntercept")
public func viewDisallowsIntercept(_ e: JNIEnvironment, _ cls: jclass, _ id: jint, _ disallow: jboolean) {
    if let n = ViewFactoryHolder.all[id]?.value?.node?.touches ?? PointerInteropFilterNode.active { n.disallowIntercept = disallow != 0 }
}
@_cdecl("Java_dev_swiftmultiplatform_Bridge_viewIntoView")
public func viewIntoView(_ e: JNIEnvironment, _ cls: jclass, _ id: jint, _ l: jint, _ t: jint, _ r: jint, _ b: jint) {
    let s = PixelGrid.scale
    ViewFactoryHolder.all[id]?.value?.node?.bringIntoView(CGRect(x: CGFloat(l) / s, y: CGFloat(t) / s, width: CGFloat(r - l) / s, height: CGFloat(b - t) / s))
}
@_cdecl("Java_dev_swiftmultiplatform_Bridge_viewScroll")
public func viewScroll(_ e: JNIEnvironment, _ cls: jclass, _ id: jint, _ before: jboolean, _ ux: jint, _ uy: jint, _ dx: jint, _ dy: jint, _ touch: jboolean) -> jlong {
    let c = ViewFactoryHolder.scroll(id, before: before != 0, used: CGPoint(x: CGFloat(ux), y: CGFloat(uy)), by: CGPoint(x: CGFloat(dx), y: CGFloat(dy)), touch: touch != 0)
    return Int64(Int32(c.x.rounded())) << 32 | Int64(UInt32(bitPattern: Int32(c.y.rounded())))
}
@_cdecl("Java_dev_swiftmultiplatform_Bridge_viewFocus")
public func viewFocus(_ e: JNIEnvironment, _ cls: jclass, _ id: jint, _ gained: jboolean) {
    MainActor.assumeIsolated { ViewFactoryHolder.all[id]?.value?.focusNode?.viewFocusChanged(gained != 0); ComposeView.current?.requestFrame() }
}
@_cdecl("Java_dev_swiftmultiplatform_Bridge_viewFling")
public func viewFling(_ e: JNIEnvironment, _ cls: jclass, _ id: jint, _ before: jboolean, _ consumed: jboolean, _ vx: jfloat, _ vy: jfloat) {
    ViewFactoryHolder.fling(id, before: before != 0, consumed: consumed != 0, CGPoint(x: CGFloat(vx), y: CGFloat(vy)))
}
#endif
