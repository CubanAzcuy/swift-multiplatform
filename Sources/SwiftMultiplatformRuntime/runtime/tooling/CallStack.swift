// The call stack's symbols on Android and Linux, for RecompositionTracer (Apple's Thread.callStackSymbols).
#if os(Android) || os(Linux)
#if os(Android)
import Android
#else
import Glibc
#endif
import SwiftMultiplatformFoundation

/// C functions Swift's modules leave out, looked up by name so that they are called as C functions.
private struct Unwinding {
    typealias Step = @convention(c) (OpaquePointer?, UnsafeMutableRawPointer?) -> Int32
    typealias Demangle = @convention(c) (UnsafePointer<CChar>?, UInt, UnsafeMutablePointer<CChar>?, UnsafeMutablePointer<UInt>?, UInt32) -> UnsafeMutablePointer<CChar>?
    let backtrace: @convention(c) (Step, UnsafeMutableRawPointer?) -> Int32
    let ip: @convention(c) (OpaquePointer?) -> UInt
    let addressInfo: @convention(c) (UnsafeRawPointer?, UnsafeMutableRawPointer) -> Int32
    /// None: names are shown as the compiler wrote them.
    let demangle: Demangle?
    static let shared = Unwinding()

    private init?() {
        guard let backtrace = Self.symbol("_Unwind_Backtrace"), let ip = Self.symbol("_Unwind_GetIP"), let info = Self.symbol("dladdr") else { return nil }
        self.backtrace = unsafeBitCast(backtrace, to: (@convention(c) (Step, UnsafeMutableRawPointer?) -> Int32).self)
        self.ip = unsafeBitCast(ip, to: (@convention(c) (OpaquePointer?) -> UInt).self)
        addressInfo = unsafeBitCast(info, to: (@convention(c) (UnsafeRawPointer?, UnsafeMutableRawPointer) -> Int32).self)
        demangle = Self.symbol("swift_demangle").map { unsafeBitCast($0, to: Demangle.self) }
    }
    /// From what is loaded, or from the library that has the unwinder.
    private static func symbol(_ name: String) -> UnsafeMutableRawPointer? {
        dlsym(dlopen(nil, RTLD_NOW), name) ?? dlsym(dlopen("libgcc_s.so.1", RTLD_NOW), name) ?? dlsym(dlopen("libc.so", RTLD_NOW), name)
            ?? dlsym(dlopen("libdl.so", RTLD_NOW), name) ?? dlsym(dlopen("libswiftCore.so", RTLD_NOW), name)
    }
}

private struct Frames {
    var ips: [UInt] = []
}

/// The functions being run, the innermost first. A function the library does not export has its library and offset instead of a name.
/// An app's own library exports none, so its lines read `libComposeApp.so + 0x1334e6c`. The build keeps a copy with the names:
/// `llvm-symbolizer --obj=.build/symbols/arm64-v8a/libComposeApp.so 0x1334e6c | swift demangle` (llvm-symbolizer is in Android's NDK).
func callStackSymbols(limit: Int = 64) -> [String] {
    guard let unwinding = Unwinding.shared else { return [] }
    var frames = Frames()
    frames.ips.reserveCapacity(limit)
    withUnsafeMutablePointer(to: &frames) { p in
        _ = unwinding.backtrace({ context, arg in
            guard let frames = arg?.assumingMemoryBound(to: Frames.self), let ip = Unwinding.shared?.ip(context) else { return 5 }
            if ip == 0 || frames.pointee.ips.count == 64 { return 5 }        // _URC_END_OF_STACK
            frames.pointee.ips.append(ip)
            return 0
        }, p)
    }
    // Dl_info: the library's path and start, the symbol's name and address.
    return frames.ips.prefix(limit).map { ip in
        withUnsafeTemporaryAllocation(of: UInt.self, capacity: 4) { info in
            info.initialize(repeating: 0)
            guard unwinding.addressInfo(UnsafeRawPointer(bitPattern: ip), UnsafeMutableRawPointer(info.baseAddress!)) != 0 else { return "0x" + String(ip, radix: 16) }
            let path = UnsafePointer<CChar>(bitPattern: info[0]).map { String(cString: $0) } ?? "?"
            let library = path.split(separator: "/").last.map(String.init) ?? path
            guard let name = UnsafePointer<CChar>(bitPattern: info[2]) else { return "\(library) + 0x" + String(ip - info[1], radix: 16) }
            var shown = String(cString: name)
            if let d = unwinding.demangle?(name, UInt(strlen(name)), nil, nil, 0) { shown = String(cString: d); free(d) }
            return "\(library) \(shown) + \(ip - info[3])"
        }
    }
}
#endif
