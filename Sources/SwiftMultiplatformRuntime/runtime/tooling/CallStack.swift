// The call stack's symbols on Android and Linux, for RecompositionTracer (Apple's Thread.callStackSymbols).
#if os(Android) || os(Linux)
#if os(Android)
import Android
#else
import Glibc
#endif
import SwiftMultiplatformFoundation

@_silgen_name("_Unwind_Backtrace")
private func unwindBacktrace(_ step: @convention(c) (OpaquePointer?, UnsafeMutableRawPointer?) -> Int32, _ arg: UnsafeMutableRawPointer?) -> Int32
@_silgen_name("_Unwind_GetIP") private func unwindIP(_ context: OpaquePointer?) -> UInt
@_silgen_name("dladdr") private func addressInfo(_ address: UnsafeRawPointer?, _ info: UnsafeMutableRawPointer) -> Int32
@_silgen_name("swift_demangle")
private func demangle(_ name: UnsafePointer<CChar>?, _ length: UInt, _ out: UnsafeMutablePointer<CChar>?, _ outSize: UnsafeMutablePointer<UInt>?,
                      _ flags: UInt32) -> UnsafeMutablePointer<CChar>?

private struct Frames {
    var ips: [UInt] = []
}

/// The functions being run, the innermost first. A function the library does not export has its library and offset instead of a name.
/// An app's own library exports none, so its lines read `libComposeApp.so + 0x1334e6c`. The build keeps a copy with the names:
/// `llvm-symbolizer --obj=.build/symbols/arm64-v8a/libComposeApp.so 0x1334e6c | swift demangle` (llvm-symbolizer is in Android's NDK).
func callStackSymbols(limit: Int = 64) -> [String] {
    var frames = Frames()
    frames.ips.reserveCapacity(limit)
    withUnsafeMutablePointer(to: &frames) { p in
        _ = unwindBacktrace({ context, arg in
            guard let frames = arg?.assumingMemoryBound(to: Frames.self) else { return 5 }
            let ip = unwindIP(context)
            if ip == 0 || frames.pointee.ips.count == 64 { return 5 }        // _URC_END_OF_STACK
            frames.pointee.ips.append(ip)
            return 0
        }, p)
    }
    // Dl_info: the library's path and start, the symbol's name and address.
    return frames.ips.prefix(limit).map { ip in
        withUnsafeTemporaryAllocation(of: UInt.self, capacity: 4) { info in
            info.initialize(repeating: 0)
            guard addressInfo(UnsafeRawPointer(bitPattern: ip), UnsafeMutableRawPointer(info.baseAddress!)) != 0 else { return "0x" + String(ip, radix: 16) }
            let path = UnsafePointer<CChar>(bitPattern: info[0]).map { String(cString: $0) } ?? "?"
            let library = path.split(separator: "/").last.map(String.init) ?? path
            guard let name = UnsafePointer<CChar>(bitPattern: info[2]) else { return "\(library) + 0x" + String(ip - info[1], radix: 16) }
            var shown = String(cString: name)
            if let d = demangle(name, UInt(strlen(name)), nil, nil, 0) { shown = String(cString: d); free(d) }
            return "\(library) \(shown) + \(ip - info[3])"
        }
    }
}
#endif
