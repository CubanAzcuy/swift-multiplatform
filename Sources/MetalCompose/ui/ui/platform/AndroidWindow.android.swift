/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if os(Android)
import ComposeFoundation
import MetalComposeRuntime

// What Kotlin tells Swift about the window, the settings and the fingers.

/// Size in dp and Android's settings (`Configuration`, `AccessibilityManager`).
public struct AndroidWindow {
    public var width: CGFloat, height: CGFloat, density: CGFloat, fontScale: CGFloat
    public var isNight = false, isRtl = false, isFocused = true, touchExploration = false, switchAccess = false
    public var reducesMotion = false, bold = false
    var values: PlatformValues {
        PlatformValues(
            density: Density(density: density, fontScale: fontScale),
            configuration: Configuration(screenWidthDp: width, screenHeightDp: height, orientation: width > height ? .landscape : .portrait,
                                         isNightMode: isNight, fontScale: fontScale, locale: .current,
                                         horizontalSizeClass: width < 600 ? .compact : .regular, verticalSizeClass: height < 480 ? .compact : .regular),
            windowInfo: WindowInfo(isWindowFocused: isFocused, containerSize: CGSize(width: width, height: height)),
            accessibility: AccessibilitySettings(isVoiceOverRunning: touchExploration, isSwitchControlRunning: switchAccess, isReduceMotionEnabled: reducesMotion,
                                                 isReduceTransparencyEnabled: false, isBoldTextEnabled: bold, isInvertColorsEnabled: false,
                                                 isDarkerSystemColorsEnabled: false, prefersCrossFadeTransitions: reducesMotion, shouldDifferentiateWithoutColor: false),
            layoutDirection: isRtl ? .rtl : .ltr)
    }
}
/// `WindowInsets` in dp.
public struct AndroidInsets {
    public var systemBars: WindowInsets, statusBar: CGFloat
    /// The keyboard now, and where its animation ends.
    public var ime: CGFloat, imeTarget: CGFloat
}
public enum AndroidTouch: Int32 { case down = 0, up = 1, move = 2, cancel = 3 }
public struct AndroidFinger { public var id: Int64, x: Float, y: Float, pressure: Float, type: PointerType }

/// `rememberSaveable`'s values as bytes for Android's `Bundle`.
enum SavedState {
    /// Leaves out what it can't write; the app then starts with that value as new.
    static func encode(_ d: [String: Any]) -> [UInt8] {
        let entries = d.compactMap { k, v in bytes(v).map { bytes(k)! + $0 } }
        return [8] + number(UInt64(entries.count)) + entries.joined()
    }
    static func decode(_ b: [UInt8]) -> [String: Any] {
        var i = 0
        return b.isEmpty ? [:] : take(b, &i) as? [String: Any] ?? [:]
    }
    private static func number(_ n: UInt64) -> [UInt8] { (0..<8).map { UInt8(truncatingIfNeeded: n >> (8 * UInt64($0))) } }
    private static func bytes(_ v: Any) -> [UInt8]? {
        switch v {
        case let x as Bool: return [1, x ? 1 : 0]
        case let x as Int: return [2] + number(UInt64(bitPattern: Int64(x)))
        case let x as Double: return [3] + number(x.bitPattern)
        case let x as Float: return [4] + number(UInt64(x.bitPattern))
        case let x as CGFloat: return [5] + number(Double(x).bitPattern)
        case let x as String: let u = Array(x.utf8); return [6] + number(UInt64(u.count)) + u
        case let x as Int64: return [9] + number(UInt64(bitPattern: x))
        case let x as Int32: return [10] + number(UInt64(bitPattern: Int64(x)))
        case let x as UInt: return [11] + number(UInt64(x))
        case let x as [String: Any]:
            var o = [8] + number(UInt64(x.count))
            for (k, e) in x { guard let e = bytes(e) else { return nil }; o += bytes(k)! + e }
            return o
        case let x as [Any]:
            var o = [7] + number(UInt64(x.count))
            for e in x { guard let e = bytes(e) else { return nil }; o += e }
            return o
        default: return nil
        }
    }
    /// Nil for anything damaged or unknown: the app then starts without it.
    private static func take(_ b: [UInt8], _ i: inout Int) -> Any? {
        func number() -> UInt64? {
            guard i + 8 <= b.count else { return nil }
            defer { i += 8 }
            return (0..<8).reduce(0) { $0 | UInt64(b[i + $1]) << (8 * UInt64($1)) }
        }
        func count() -> Int? { number().flatMap { $0 <= UInt64(b.count) ? Int($0) : nil } }
        guard i < b.count else { return nil }
        let kind = b[i]; i += 1
        switch kind {
        case 1: guard i < b.count else { return nil }; i += 1; return b[i - 1] != 0
        case 2: return number().map { Int(Int64(bitPattern: $0)) }
        case 3: return number().map { Double(bitPattern: $0) }
        case 4: return number().map { Float(bitPattern: UInt32(truncatingIfNeeded: $0)) }
        case 5: return number().map { CGFloat(Double(bitPattern: $0)) }
        case 6:
            guard let n = count(), i + n <= b.count else { return nil }
            defer { i += n }
            return String(decoding: b[i..<i + n], as: UTF8.self)
        case 7:
            guard let n = count() else { return nil }
            var a: [Any] = []
            for _ in 0..<n { guard let e = take(b, &i) else { return nil }; a.append(e) }
            return a
        case 8:
            guard let n = count() else { return nil }
            var d: [String: Any] = [:]
            for _ in 0..<n { guard let k = take(b, &i) as? String, let e = take(b, &i) else { return nil }; d[k] = e }
            return d
        case 9: return number().map { Int64(bitPattern: $0) }
        case 10: return number().map { Int32(truncatingIfNeeded: $0) }
        case 11: return number().map { UInt($0) }
        default: return nil
        }
    }
}
#endif
