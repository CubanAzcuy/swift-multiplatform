/*
 * Copyright 2024 The Android Open Source Project
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *      http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */
// Modified for SwiftMultiplatform: translated to Swift. The encoder of SpanStyles is shared by all platforms and writes android.os.Parcel's bytes itself; ClipboardUtils is in the file of each platform.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// A part of a copied text with its SpanStyle written down: Android's Annotation "androidx.compose.text.SpanStyle" on a Spannable.
struct ClipSpan: Equatable, Sendable {
    let start: Int, end: Int, value: String
}

extension AnnotatedString {
    /// Its SpanStyles as they go on the clipboard (AnnotatedString.convertToCharSequence).
    var clipSpans: [ClipSpan] {
        spanStyles.map { r in
            var e = EncodeHelper()
            e.encode(r.item)
            return ClipSpan(start: r.start, end: r.end, value: e.encodedString())
        }
    }
    /// CharSequence.convertToAnnotatedString.
    init(_ text: String, clipSpans: [ClipSpan]) {
        let length = text.utf16.count
        self.init(text, spanStyles: clipSpans.compactMap { s in
            guard s.start >= 0, s.start <= s.end, s.end <= length else { return nil }
            var d = DecodeHelper(s.value)
            return AnnotatedString.Range(d.decodeSpanStyle(), start: s.start, end: s.end)
        })
    }
}

/// Writes a SpanStyle as an android.os.Parcel would hold it, so that Compose's own apps can read it: everything takes four bytes at least.
struct EncodeHelper {
    private var bytes: [UInt8] = []

    func encodedString() -> String { ClipBase64.encode(bytes) }

    mutating func encode(_ spanStyle: SpanStyle) {
        if let c = spanStyle.color { byte(COLOR_ID); encode(c) }
        if spanStyle.fontSize.isSpecified { byte(FONT_SIZE_ID); encode(spanStyle.fontSize) }
        if let w = spanStyle.fontWeight { byte(FONT_WEIGHT_ID); int(Int32(w.weight)) }
        if let s = spanStyle.fontStyle { byte(FONT_STYLE_ID); byte(s == .italic ? 1 : 0) }
        if let s = spanStyle.fontSynthesis { byte(FONT_SYNTHESIS_ID); byte(s == .All ? 1 : s == .Weight ? 2 : s == .Style ? 3 : 0) }
        if let f = spanStyle.fontFeatureSettings { byte(FONT_FEATURE_SETTINGS_ID); string(f) }
        if spanStyle.letterSpacing.isSpecified { byte(LETTER_SPACING_ID); encode(spanStyle.letterSpacing) }
        if let b = spanStyle.baselineShift { byte(BASELINE_SHIFT_ID); float(b.multiplier) }
        if let t = spanStyle.textGeometricTransform { byte(TEXT_GEOMETRIC_TRANSFORM_ID); float(t.scaleX); float(t.skewX) }
        if let c = spanStyle.background { byte(BACKGROUND_ID); encode(c) }
        if let d = spanStyle.textDecoration { byte(TEXT_DECORATION_ID); int(Int32(d.rawValue)) }
        if let s = spanStyle.shadow { byte(SHADOW_ID); encode(s.color); float(s.offset.x); float(s.offset.y); float(s.blurRadius) }
    }
    mutating func encode(_ textUnit: TextUnit) {
        switch textUnit {
        case .unspecified: byte(UNIT_TYPE_UNSPECIFIED)
        case .sp(let v): byte(UNIT_TYPE_SP); float(v)
        case .em(let v): byte(UNIT_TYPE_EM); float(v)
        }
    }
    /// Color.value of an sRGB colour: ARGB in the upper half.
    mutating func encode(_ color: Color) {
        func part(_ v: Float) -> UInt64 { UInt64(min(max(v, 0), 1) * 255 + 0.5) }
        let argb = part(color.a) << 24 | part(color.r) << 16 | part(color.g) << 8 | part(color.b)
        word(argb << 32)
    }
    private mutating func word<T: FixedWidthInteger>(_ v: T) { withUnsafeBytes(of: v.littleEndian) { bytes.append(contentsOf: $0) } }
    private mutating func byte(_ v: Int32) { word(v) }
    private mutating func int(_ v: Int32) { word(v) }
    private mutating func float(_ v: CGFloat) { word(Float(v).bitPattern) }
    /// Its length, its UTF-16 with a zero after it, and zeros up to four bytes.
    private mutating func string(_ s: String) {
        let units = Array(s.utf16)
        word(Int32(units.count))
        for u in units { word(u) }
        word(UInt16(0))
        while bytes.count % 4 != 0 { bytes.append(0) }
    }
}

struct DecodeHelper {
    private let bytes: [UInt8]
    private var at = 0
    init(_ string: String) { bytes = ClipBase64.decode(string) }

    /// Stops at what is cut short or unknown and keeps what came before.
    mutating func decodeSpanStyle() -> SpanStyle {
        var style = SpanStyle()
        while let id: Int32 = word() {
            switch id {
            case COLOR_ID: guard let c = color() else { return style }; style.color = c
            case FONT_SIZE_ID: guard let u = textUnit() else { return style }; style.fontSize = u
            case FONT_WEIGHT_ID: guard let w: Int32 = word() else { return style }; style.fontWeight = FontWeight(Int(w))
            case FONT_STYLE_ID: guard let s: Int32 = word() else { return style }; style.fontStyle = s == 1 ? .italic : .normal
            case FONT_SYNTHESIS_ID:
                guard let s: Int32 = word() else { return style }
                style.fontSynthesis = s == 1 ? .All : s == 2 ? .Weight : s == 3 ? .Style : FontSynthesis.None
            case FONT_FEATURE_SETTINGS_ID: guard let s = string() else { return style }; style.fontFeatureSettings = s
            case LETTER_SPACING_ID: guard let u = textUnit() else { return style }; style.letterSpacing = u
            case BASELINE_SHIFT_ID: guard let f = float() else { return style }; style.baselineShift = BaselineShift(f)
            case TEXT_GEOMETRIC_TRANSFORM_ID:
                guard let x = float(), let skew = float() else { return style }
                style.textGeometricTransform = TextGeometricTransform(scaleX: x, skewX: skew)
            case BACKGROUND_ID: guard let c = color() else { return style }; style.background = c
            case TEXT_DECORATION_ID: guard let m: Int32 = word() else { return style }; style.textDecoration = TextDecoration(rawValue: Int(m) & 3)
            case SHADOW_ID:
                guard let c = color(), let x = float(), let y = float(), let r = float() else { return style }
                style.shadow = Shadow(color: c, offset: CGPoint(x: x, y: y), blurRadius: r)
            default: return style
            }
        }
        return style
    }
    private mutating func word<T: FixedWidthInteger>() -> T? {
        let n = MemoryLayout<T>.size
        guard at + n <= bytes.count else { return nil }
        var v: T = 0
        for i in 0..<n { v |= T(truncatingIfNeeded: UInt64(bytes[at + i]) << (8 * UInt64(i))) }
        at += n
        return v
    }
    private mutating func float() -> CGFloat? { let v: UInt32? = word(); return v.map { CGFloat(Float(bitPattern: $0)) } }
    private mutating func color() -> Color? {
        guard let v: UInt64 = word() else { return nil }
        // Another colour space: half floats and ten bits of alpha. Read as they are.
        if v & 0x3F != 0 {
            func half(_ shift: UInt64) -> Float { Self.half(UInt16(truncatingIfNeeded: v >> shift)) }
            return Color(half(48), half(32), half(16), Float((v >> 6) & 0x3FF) / 1023)
        }
        func part(_ shift: UInt64) -> Float { Float((v >> shift) & 0xFF) / 255 }
        return Color(part(48), part(40), part(32), part(56))
    }
    private static func half(_ b: UInt16) -> Float {
        let sign: Float = b & 0x8000 != 0 ? -1 : 1, e = Int(b >> 10) & 31, m = Float(b & 0x3FF) / 1024
        return e == 0 ? sign * m * 0x1p-14 : sign * (1 + m) * Float(sign: .plus, exponent: e - 15, significand: 1)
    }
    private mutating func textUnit() -> TextUnit? {
        guard let type: Int32 = word() else { return nil }
        guard type == UNIT_TYPE_SP || type == UNIT_TYPE_EM else { return .unspecified }
        return float().map { type == UNIT_TYPE_SP ? .sp($0) : .em($0) }
    }
    private mutating func string() -> String? {
        guard let count: Int32 = word(), count >= 0, at + (Int(count) + 1) * 2 <= bytes.count else { return nil }
        var units: [UInt16] = []
        for _ in 0..<count { if let u: UInt16 = word() { units.append(u) } }
        at = (at + 2 + 3) & ~3
        return String(decoding: units, as: UTF16.self)
    }
}

/// android.util.Base64: written without line breaks, read with them or anything else that isn't of the alphabet.
enum ClipBase64 {
    private static let alphabet = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/".utf8)
    static func encode(_ bytes: [UInt8]) -> String {
        var out: [UInt8] = []
        for i in stride(from: 0, to: bytes.count, by: 3) {
            let n = min(3, bytes.count - i)
            let v = UInt32(bytes[i]) << 16 | (n > 1 ? UInt32(bytes[i + 1]) << 8 : 0) | (n > 2 ? UInt32(bytes[i + 2]) : 0)
            for k in 0..<4 { out.append(k <= n ? alphabet[Int(v >> UInt32(18 - 6 * k)) & 63] : UInt8(ascii: "=")) }
        }
        return String(decoding: out, as: UTF8.self)
    }
    static func decode(_ s: String) -> [UInt8] {
        var out: [UInt8] = [], v: UInt32 = 0, bits = 0
        for c in s.utf8 {
            guard let d = alphabet.firstIndex(of: c) else { continue }
            v = v << 6 | UInt32(d); bits += 6
            if bits >= 8 { bits -= 8; out.append(UInt8(truncatingIfNeeded: v >> UInt32(bits))) }
        }
        return out
    }
}

private let UNIT_TYPE_UNSPECIFIED: Int32 = 0, UNIT_TYPE_SP: Int32 = 1, UNIT_TYPE_EM: Int32 = 2
private let COLOR_ID: Int32 = 1, FONT_SIZE_ID: Int32 = 2, FONT_WEIGHT_ID: Int32 = 3, FONT_STYLE_ID: Int32 = 4
private let FONT_SYNTHESIS_ID: Int32 = 5, FONT_FEATURE_SETTINGS_ID: Int32 = 6, LETTER_SPACING_ID: Int32 = 7
private let BASELINE_SHIFT_ID: Int32 = 8, TEXT_GEOMETRIC_TRANSFORM_ID: Int32 = 9, BACKGROUND_ID: Int32 = 10
private let TEXT_DECORATION_ID: Int32 = 11, SHADOW_ID: Int32 = 12
#endif
