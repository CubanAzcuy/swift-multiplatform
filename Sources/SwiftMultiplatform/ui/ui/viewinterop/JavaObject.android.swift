/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if os(Android)
import Android
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

/// A value on its way to or from Java.
public enum JavaValue: ExpressibleByNilLiteral, ExpressibleByBooleanLiteral, ExpressibleByIntegerLiteral, ExpressibleByFloatLiteral, ExpressibleByStringLiteral {
    case null, bool(Bool), int(Int32), long(Int64), float(Float), double(Double), string(String), object(JavaObject)
    public init(nilLiteral: ()) { self = .null }
    public init(booleanLiteral b: Bool) { self = .bool(b) }
    public init(integerLiteral i: Int32) { self = .int(i) }
    public init(floatLiteral f: Double) { self = .double(f) }
    public init(stringLiteral s: String) { self = .string(s) }

    public var bool: Bool? { if case .bool(let b) = self { b } else { nil } }
    public var int: Int? { switch self { case .int(let i): Int(i); case .long(let l): Int(l); default: nil } }
    public var double: Double? { switch self { case .float(let f): Double(f); case .double(let d): d; case .int(let i): Double(i); case .long(let l): Double(l); default: nil } }
    /// A String. Other texts, an Editable for example, are objects: call their `toString`.
    public var string: String? { if case .string(let s) = self { s } else { nil } }
    public var object: JavaObject? { if case .object(let o) = self { o } else { nil } }
}

/// An object of Android's or of your own Kotlin code, used by name:
///
///     let view = JavaObject("android.widget.TextView", .object(context))!
///     view.call("setText", "Hello")
///     view.set("setOnClickListener", "android.view.View$OnClickListener") { _, _ in clicks.value += 1; return nil }
///
/// Only for the main thread. A method that doesn't exist or throws is told in the log, and gives null. A release build
/// that removes unused code needs a keep rule for your own classes; Android's are always there.
public final class JavaObject: Hashable {
    let ref: jobject
    /// Keeps the object that `local` names; `local` itself is let go of.
    init(_ e: JNIEnvironment, local: jobject) {
        let f = e.pointee!.pointee
        ref = f.NewGlobalRef!(e, local)!
        f.DeleteLocalRef!(e, local)
    }
    deinit { let r = ref; onThisThread { e, f in f.DeleteGlobalRef!(e, r) } }

    /// Makes one. `className` as Android writes it, with `$` before an inner class.
    public convenience init?(_ className: String, _ args: JavaValue...) {
        guard let o = Java.shared.invoke(Java.shared.create, [.string(className)], args).object else { return nil }
        self.init(sharing: o)
    }
    private init(sharing o: JavaObject) { ref = onThisThread { e, f in f.NewGlobalRef!(e, o.ref)! } }

    @discardableResult public func call(_ method: String, _ args: JavaValue...) -> JavaValue { Java.shared.invoke(Java.shared.call, [.object(self), .null, .string(method)], args) }
    @discardableResult public static func call(_ className: String, _ method: String, _ args: JavaValue...) -> JavaValue { Java.shared.invoke(Java.shared.call, [.null, .string(className), .string(method)], args) }
    /// A public field, or with a class a constant such as `Color.RED`.
    public func field(_ name: String) -> JavaValue { Java.shared.field(self, nil, name, nil) }
    public func setField(_ name: String, _ v: JavaValue) { _ = Java.shared.field(self, nil, name, v) }
    public static func field(_ className: String, _ name: String) -> JavaValue { Java.shared.field(nil, className, name, nil) }

    /// An object with that interface (or several, with commas between), whose methods `handler` runs on the main thread.
    /// The handler is held as long as Java holds the object: capture the view it is set on weakly (`[weak view]`), or
    /// neither of the two is ever freed.
    public static func listener(_ interface: String, _ handler: @escaping (_ method: String, _ args: [JavaValue]) -> JavaValue) -> JavaObject? {
        Java.shared.listener(interface, handler)
    }
    /// Sets a listener: `setter` is the view's method for it.
    public func set(_ setter: String, _ interface: String, _ handler: @escaping (_ method: String, _ args: [JavaValue]) -> JavaValue) {
        if let l = JavaObject.listener(interface, handler) { call(setter, .object(l)) }
    }

    public static func == (a: JavaObject, b: JavaObject) -> Bool { a === b || onThisThread { e, f in f.IsSameObject!(e, a.ref, b.ref) != 0 } }
    // By identity, as `==`: `hashCode()` changes with what a mutable object holds.
    public func hash(into h: inout Hasher) { h.combine(JavaObject.call("java.lang.System", "identityHashCode", .object(self)).int) }
}

/// The Swift half of JavaCalls.kt.
final class Java {
    nonisolated(unsafe) static let shared = Java()
    private let cls: jclass, objects: jclass, box: jmethodID, kind: jmethodID, get: jmethodID, make: jmethodID
    let create: jmethodID, call: jmethodID
    private let out: UnsafeMutablePointer<Int64>
    private var handlers: [Int64: (String, [JavaValue]) -> JavaValue] = [:], last: Int64 = 0

    private init() {
        (cls, objects, box, kind, get, make, create, call, out) = onThisThread { e, f in
            // From the app's class loader, by way of the bridge: FindClass knows only Android's own classes when no Java called us.
            let c = f.NewGlobalRef!(e, javaClass(e, "dev.swiftmultiplatform.interop.JavaCalls"))!
            func id(_ n: String, _ s: String) -> jmethodID { f.GetStaticMethodID!(e, c, n, s)! }
            let field = f.GetStaticMethodID!(e, c, "getOut", "()Ljava/nio/ByteBuffer;")!
            let buffer = f.CallStaticObjectMethodA!(e, c, field, nil)!
            return (c, f.NewGlobalRef!(e, f.FindClass!(e, "java/lang/Object"))!, id("box", "(IJ)Ljava/lang/Object;"), id("kind", "(Ljava/lang/Object;)I"),
                    id("field", "(Ljava/lang/Object;Ljava/lang/String;Ljava/lang/String;ZLjava/lang/Object;)Ljava/lang/Object;"), id("listener", "(Ljava/lang/String;J)Ljava/lang/Object;"),
                    id("create", "(Ljava/lang/String;[Ljava/lang/Object;)Ljava/lang/Object;"), id("call", "(Ljava/lang/Object;Ljava/lang/String;Ljava/lang/String;[Ljava/lang/Object;)Ljava/lang/Object;"),
                    f.GetDirectBufferAddress!(e, buffer)!.assumingMemoryBound(to: Int64.self))
        }
    }

    /// A new local reference, or nil for null.
    private func java(_ v: JavaValue, _ e: JNIEnvironment, _ f: JNINativeInterface) -> jobject? {
        func boxed(_ k: Int32, _ bits: Int64) -> jobject? { f.CallStaticObjectMethodA!(e, cls, box, [jvalue(i: k), jvalue(j: bits)]) }
        switch v {
        case .null: return nil
        case .bool(let b): return boxed(1, b ? 1 : 0)
        case .int(let i): return boxed(2, Int64(i))
        case .long(let l): return boxed(3, l)
        case .float(let x): return boxed(4, Int64(Int32(bitPattern: x.bitPattern)))
        case .double(let d): return boxed(5, Int64(bitPattern: d.bitPattern))
        case .string(let s): let u = Array(s.utf16); return u.withUnsafeBufferPointer { f.NewString!(e, $0.baseAddress, jsize($0.count)) }
        case .object(let o): return f.NewLocalRef!(e, o.ref)
        }
    }
    /// Takes over the local reference.
    private func swift(_ o: jobject?, _ e: JNIEnvironment, _ f: JNINativeInterface) -> JavaValue {
        guard let o else { return .null }
        let k = f.CallStaticIntMethodA!(e, cls, kind, [jvalue(l: o)]), bits = out.pointee
        if k == 7 { return .object(JavaObject(e, local: o)) }
        defer { f.DeleteLocalRef!(e, o) }
        switch k {
        case 1: return .bool(bits != 0)
        case 2: return .int(Int32(truncatingIfNeeded: bits))
        case 3: return .long(bits)
        case 4: return .float(Float(bitPattern: UInt32(truncatingIfNeeded: bits)))
        case 5: return .double(Double(bitPattern: UInt64(bitPattern: bits)))
        case 6: return .string(swiftString(e, o))
        default: return .null
        }
    }
    func invoke(_ method: jmethodID, _ first: [JavaValue], _ args: [JavaValue]) -> JavaValue {
        onThisThread { e, f in
            var locals = first.map { java($0, e, f) }
            let list = f.NewObjectArray!(e, jsize(args.count), objects, nil)
            for (i, a) in args.enumerated() where true { let l = java(a, e, f); f.SetObjectArrayElement!(e, list, jsize(i), l); if let l { f.DeleteLocalRef!(e, l) } }
            locals.append(list)
            defer { for case let l? in locals { f.DeleteLocalRef!(e, l) } }
            return swift(f.CallStaticObjectMethodA!(e, cls, method, locals.map { jvalue(l: $0) }), e, f)
        }
    }
    func field(_ o: JavaObject?, _ className: String?, _ name: String, _ new: JavaValue?) -> JavaValue {
        onThisThread { e, f in
            let c = className.flatMap { java(.string($0), e, f) }, n = java(.string(name), e, f), v = new.flatMap { java($0, e, f) }
            defer { for case let l? in [c, n, v] { f.DeleteLocalRef!(e, l) } }
            return swift(f.CallStaticObjectMethodA!(e, cls, get, [jvalue(l: o?.ref), jvalue(l: c), jvalue(l: n), jvalue(z: new == nil ? 0 : 1), jvalue(l: v)]), e, f)
        }
    }
    func listener(_ interface: String, _ handler: @escaping (String, [JavaValue]) -> JavaValue) -> JavaObject? {
        last += 1
        handlers[last] = handler
        return onThisThread { e, f in
            let i = java(.string(interface), e, f)
            defer { if let i { f.DeleteLocalRef!(e, i) } }
            return swift(f.CallStaticObjectMethodA!(e, cls, make, [jvalue(l: i), jvalue(j: last)]), e, f).object
        }
    }
    func called(_ id: Int64, _ method: String, _ args: jobjectArray, _ e: JNIEnvironment) -> jobject? {
        guard let h = handlers[id] else { return nil }
        let f = e.pointee!.pointee
        let answer = h(method, (0..<f.GetArrayLength!(e, args)).map { swift(f.GetObjectArrayElement!(e, args, $0), e, f) })
        ComposeView.current?.requestFrame()
        return java(answer, e, f)
    }
    func forget(_ id: Int64) { handlers[id] = nil }
}

@_cdecl("Java_dev_swiftmultiplatform_interop_JavaCalls_called")
public func javaCalled(_ e: JNIEnvironment, _ cls: jclass, _ id: jlong, _ method: jstring, _ args: jobjectArray) -> jobject? { Java.shared.called(id, swiftString(e, method), args, e) }
@_cdecl("Java_dev_swiftmultiplatform_interop_JavaCalls_forgotten")
public func javaForgotten(_ e: JNIEnvironment, _ cls: jclass, _ id: jlong) { Java.shared.forget(id) }
#endif
