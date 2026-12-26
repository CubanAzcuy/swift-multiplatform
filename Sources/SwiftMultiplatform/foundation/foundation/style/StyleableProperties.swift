/*
 * Copyright 2026 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift: a struct with one UInt64 set for primitive and object ids, so there are no packed text enums or widening between two sets; lerp writes the transform origin (Kotlin's lerpLayer writes translation there); no fontSynthesis; shapes are blended here.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Property ids: the bit of each in a `UInt64` set.
enum StyleId {
    static let contentPaddingStart = 0
    static let contentPaddingEnd = 1
    static let contentPaddingTop = 2
    static let contentPaddingBottom = 3
    static let externalPaddingStart = 4
    static let externalPaddingEnd = 5
    static let externalPaddingTop = 6
    static let externalPaddingBottom = 7
    static let borderWidth = 8
    static let width = 9
    static let height = 10
    static let widthFraction = 11
    static let heightFraction = 12
    static let left = 13
    static let top = 14
    static let right = 15
    static let bottom = 16
    static let minWidth = 17
    static let minHeight = 18
    static let maxWidth = 19
    static let maxHeight = 20
    static let alpha = 21
    static let scaleX = 22
    static let scaleY = 23
    static let translationX = 24
    static let translationY = 25
    static let rotationX = 26
    static let rotationY = 27
    static let rotationZ = 28
    static let transformOriginX = 29
    static let transformOriginY = 30
    static let clip = 31
    static let zIndex = 32
    static let cameraDistance = 33
    static let backgroundColor = 34
    static let borderColor = 35
    static let foregroundColor = 36
    static let contentColor = 37
    static let textDecoration = 38
    static let fontWeight = 39
    static let fontStyle = 40
    static let textAlign = 41
    static let textDirection = 42
    static let baselineShift = 43
    static let hyphens = 44
    static let textMotion = 45
    static let fontSize = 46
    static let lineHeight = 47
    static let letterSpacing = 48
    static let lineBreak = 49
    static let borderBrush = 50
    static let backgroundBrush = 51
    static let foregroundBrush = 52
    static let shape = 53
    static let colorFilter = 54
    static let dropShadow = 55
    static let innerShadow = 56
    static let contentBrush = 57
    static let fontFamily = 58
    static let fontSynthesis = 59
    static let textIndent = 60
}

@inline(__always) func bit(_ id: Int) -> UInt64 { 1 << UInt64(id) }
func forEachBit(_ set: UInt64, _ block: (Int) -> Void) {
    var rest = set
    while rest != 0 {
        block(rest.trailingZeroBitCount)
        rest &= rest - 1
    }
}
private func bits(_ ids: [Int]) -> UInt64 { ids.reduce(0) { $0 | bit($1) } }

let InnerLayoutFlag = 1 << 0
let DrawFlag = 1 << 1
let LayerFlag = 1 << 2
let OuterLayoutFlag = 1 << 3
let TextLayoutFlag = 1 << 4
let TextDrawFlag = 1 << 5
let PhaseFlagMask = InnerLayoutFlag | DrawFlag | LayerFlag | OuterLayoutFlag | TextDrawFlag | TextLayoutFlag

private let InnerLayoutProperties = bits([StyleId.contentPaddingStart, StyleId.contentPaddingEnd, StyleId.contentPaddingTop, StyleId.contentPaddingBottom, StyleId.borderWidth])
private let OuterLayoutProperties = bits([StyleId.externalPaddingStart, StyleId.externalPaddingEnd, StyleId.externalPaddingTop, StyleId.externalPaddingBottom, StyleId.width, StyleId.height, StyleId.widthFraction, StyleId.heightFraction, StyleId.left, StyleId.top, StyleId.right, StyleId.bottom, StyleId.minWidth, StyleId.minHeight, StyleId.maxWidth, StyleId.maxHeight])
private let DrawProperties = bits([StyleId.borderWidth, StyleId.borderColor, StyleId.borderBrush, StyleId.backgroundColor, StyleId.backgroundBrush, StyleId.foregroundColor, StyleId.foregroundBrush, StyleId.shape, StyleId.dropShadow, StyleId.innerShadow])
private let LayerProperties = bits([StyleId.alpha, StyleId.scaleX, StyleId.scaleY, StyleId.translationX, StyleId.translationY, StyleId.transformOriginX, StyleId.transformOriginY, StyleId.rotationX, StyleId.rotationY, StyleId.rotationZ, StyleId.zIndex, StyleId.clip, StyleId.shape, StyleId.colorFilter])
private let TextLayoutProperties = bits([StyleId.fontFamily, StyleId.textIndent, StyleId.fontSize, StyleId.lineHeight, StyleId.letterSpacing, StyleId.baselineShift, StyleId.lineBreak, StyleId.fontWeight, StyleId.fontStyle, StyleId.textAlign, StyleId.textDirection, StyleId.hyphens, StyleId.textMotion, StyleId.fontSynthesis, StyleId.textDecoration])
private let TextDrawProperties = TextLayoutProperties | bits([StyleId.contentColor, StyleId.contentBrush])

func phaseFlagsOf(_ set: UInt64) -> Int {
    (set & InnerLayoutProperties != 0 ? InnerLayoutFlag : 0) | (set & OuterLayoutProperties != 0 ? OuterLayoutFlag : 0) |
        (set & DrawProperties != 0 ? DrawFlag : 0) | (set & LayerProperties != 0 ? LayerFlag : 0) |
        (set & TextDrawProperties != 0 ? TextDrawFlag : 0) | (set & TextLayoutProperties != 0 ? TextLayoutFlag : 0)
}
func propertiesFor(flags: Int) -> UInt64 {
    (flags & InnerLayoutFlag != 0 ? InnerLayoutProperties : 0) | (flags & OuterLayoutFlag != 0 ? OuterLayoutProperties : 0) |
        (flags & DrawFlag != 0 ? DrawProperties : 0) | (flags & LayerFlag != 0 ? LayerProperties : 0) |
        (flags & TextDrawFlag != 0 ? TextDrawProperties : 0) | (flags & TextLayoutFlag != 0 ? TextLayoutProperties : 0)
}

/// A colour and the brush that replaces it, of the four fills.
private let colorBrushPairs = [(StyleId.borderColor, StyleId.borderBrush), (StyleId.contentColor, StyleId.contentBrush),
                               (StyleId.backgroundColor, StyleId.backgroundBrush), (StyleId.foregroundColor, StyleId.foregroundBrush)]
private let colorIds = bits(colorBrushPairs.map { $0.0 })

/// With either of a pair, the other too.
func widenColorsAndBrushes(_ set: UInt64) -> UInt64 {
    var result = set
    for (color, brush) in colorBrushPairs where set & (bit(color) | bit(brush)) != 0 { result |= bit(color) | bit(brush) }
    return result
}
func filterPrimitiveColors(_ set: UInt64) -> UInt64 { set & ~colorIds }
/// What changed, as animations follow it: a changed colour moves by the time of its brush.
func animationSet(changed set: UInt64) -> UInt64 {
    var result = filterPrimitiveColors(set)
    for (color, brush) in colorBrushPairs where set & bit(color) != 0 { result |= bit(brush) }
    return result
}
private func favorBrushesOverColors(_ set: UInt64) -> UInt64 {
    var result = set
    for (color, brush) in colorBrushPairs where set & bit(brush) != 0 { result &= ~bit(color) }
    return result
}

/// The values a `styleable` style set: a plain value, so copying it allocates nothing.
struct StyleableProperties {
    var set: UInt64 = 0
    var contentPaddingStart: CGFloat = 0
    var contentPaddingEnd: CGFloat = 0
    var contentPaddingTop: CGFloat = 0
    var contentPaddingBottom: CGFloat = 0
    var externalPaddingStart: CGFloat = 0
    var externalPaddingEnd: CGFloat = 0
    var externalPaddingTop: CGFloat = 0
    var externalPaddingBottom: CGFloat = 0
    var borderWidth: CGFloat = 0
    var width: CGFloat = .nan
    var height: CGFloat = .nan
    var widthFraction: CGFloat = .nan
    var heightFraction: CGFloat = .nan
    var left: CGFloat = 0
    var top: CGFloat = 0
    var right: CGFloat = 0
    var bottom: CGFloat = 0
    var minWidth: CGFloat = .nan
    var minHeight: CGFloat = .nan
    var maxWidth: CGFloat = .nan
    var maxHeight: CGFloat = .nan
    var alpha: CGFloat = 1
    var scaleX: CGFloat = 1
    var scaleY: CGFloat = 1
    var translationX: CGFloat = 0
    var translationY: CGFloat = 0
    var rotationX: CGFloat = 0
    var rotationY: CGFloat = 0
    var rotationZ: CGFloat = 0
    var transformOriginX: CGFloat = 0.5
    var transformOriginY: CGFloat = 0.5
    var clip: Bool = false
    var zIndex: CGFloat = 0
    var cameraDistance: CGFloat = 1
    var backgroundColor: Color = .clear
    var borderColor: Color = .black
    var foregroundColor: Color = .unspecified
    var contentColor: Color = .unspecified
    var textDecoration: TextDecoration = .none
    var fontWeight: FontWeight = .normal
    var fontStyle: FontStyle = .normal
    var textAlign: TextAlign = .unspecified
    var textDirection: TextDirection = .unspecified
    var baselineShift: BaselineShift = .Unspecified
    var hyphens: Hyphens = .unspecified
    var textMotion: TextMotion = .Static
    var fontSynthesis: FontSynthesis = .None
    var fontSize: TextUnit = .unspecified
    var lineHeight: TextUnit = .unspecified
    var letterSpacing: TextUnit = .unspecified
    var lineBreak: LineBreak? = nil
    var borderBrush: Brush? = nil
    var backgroundBrush: Brush? = nil
    var foregroundBrush: Brush? = nil
    var shape: Shape = RectangleShape
    var colorFilter: ColorFilter? = nil
    var dropShadow: Shadows = .None
    var innerShadow: Shadows = .None
    var contentBrush: Brush? = nil
    var fontFamily: FontFamily? = nil
    var textIndent: TextIndent? = nil

    func has(_ id: Int) -> Bool { set & bit(id) != 0 }
    private mutating func put(_ id: Int) { set |= bit(id) }
    private mutating func put(_ id: Int, _ present: Bool) { if present { set |= bit(id) } else { set &= ~bit(id) } }

    mutating func set_contentPaddingStart(_ v: CGFloat) { put(StyleId.contentPaddingStart); contentPaddingStart = v }
    mutating func set_contentPaddingEnd(_ v: CGFloat) { put(StyleId.contentPaddingEnd); contentPaddingEnd = v }
    mutating func set_contentPaddingTop(_ v: CGFloat) { put(StyleId.contentPaddingTop); contentPaddingTop = v }
    mutating func set_contentPaddingBottom(_ v: CGFloat) { put(StyleId.contentPaddingBottom); contentPaddingBottom = v }
    mutating func set_externalPaddingStart(_ v: CGFloat) { put(StyleId.externalPaddingStart); externalPaddingStart = v }
    mutating func set_externalPaddingEnd(_ v: CGFloat) { put(StyleId.externalPaddingEnd); externalPaddingEnd = v }
    mutating func set_externalPaddingTop(_ v: CGFloat) { put(StyleId.externalPaddingTop); externalPaddingTop = v }
    mutating func set_externalPaddingBottom(_ v: CGFloat) { put(StyleId.externalPaddingBottom); externalPaddingBottom = v }
    mutating func set_borderWidth(_ v: CGFloat) { put(StyleId.borderWidth); borderWidth = v }
    mutating func set_left(_ v: CGFloat) { put(StyleId.left); left = v }
    mutating func set_top(_ v: CGFloat) { put(StyleId.top); top = v }
    mutating func set_right(_ v: CGFloat) { put(StyleId.right); right = v }
    mutating func set_bottom(_ v: CGFloat) { put(StyleId.bottom); bottom = v }
    mutating func set_minWidth(_ v: CGFloat) { put(StyleId.minWidth); minWidth = v }
    mutating func set_minHeight(_ v: CGFloat) { put(StyleId.minHeight); minHeight = v }
    mutating func set_maxWidth(_ v: CGFloat) { put(StyleId.maxWidth); maxWidth = v }
    mutating func set_maxHeight(_ v: CGFloat) { put(StyleId.maxHeight); maxHeight = v }
    mutating func set_alpha(_ v: CGFloat) { put(StyleId.alpha); alpha = v }
    mutating func set_scaleX(_ v: CGFloat) { put(StyleId.scaleX); scaleX = v }
    mutating func set_scaleY(_ v: CGFloat) { put(StyleId.scaleY); scaleY = v }
    mutating func set_translationX(_ v: CGFloat) { put(StyleId.translationX); translationX = v }
    mutating func set_translationY(_ v: CGFloat) { put(StyleId.translationY); translationY = v }
    mutating func set_rotationX(_ v: CGFloat) { put(StyleId.rotationX); rotationX = v }
    mutating func set_rotationY(_ v: CGFloat) { put(StyleId.rotationY); rotationY = v }
    mutating func set_rotationZ(_ v: CGFloat) { put(StyleId.rotationZ); rotationZ = v }
    mutating func set_transformOriginX(_ v: CGFloat) { put(StyleId.transformOriginX); transformOriginX = v }
    mutating func set_transformOriginY(_ v: CGFloat) { put(StyleId.transformOriginY); transformOriginY = v }
    mutating func set_clip(_ v: Bool) { put(StyleId.clip); clip = v }
    mutating func set_zIndex(_ v: CGFloat) { put(StyleId.zIndex); zIndex = v }
    mutating func set_cameraDistance(_ v: CGFloat) { put(StyleId.cameraDistance); cameraDistance = v }
    mutating func set_textDecoration(_ v: TextDecoration) { put(StyleId.textDecoration); textDecoration = v }
    mutating func set_fontWeight(_ v: FontWeight) { put(StyleId.fontWeight); fontWeight = v }
    mutating func set_fontStyle(_ v: FontStyle) { put(StyleId.fontStyle); fontStyle = v }
    mutating func set_textAlign(_ v: TextAlign) { put(StyleId.textAlign); textAlign = v }
    mutating func set_textDirection(_ v: TextDirection) { put(StyleId.textDirection); textDirection = v }
    mutating func set_baselineShift(_ v: BaselineShift) { put(StyleId.baselineShift); baselineShift = v }
    mutating func set_hyphens(_ v: Hyphens) { put(StyleId.hyphens); hyphens = v }
    mutating func set_textMotion(_ v: TextMotion) { put(StyleId.textMotion); textMotion = v }
    mutating func set_fontSynthesis(_ v: FontSynthesis) { put(StyleId.fontSynthesis); fontSynthesis = v }
    mutating func set_fontSize(_ v: TextUnit) { put(StyleId.fontSize); fontSize = v }
    mutating func set_lineHeight(_ v: TextUnit) { put(StyleId.lineHeight); lineHeight = v }
    mutating func set_letterSpacing(_ v: TextUnit) { put(StyleId.letterSpacing); letterSpacing = v }
    mutating func set_lineBreak(_ v: LineBreak?) { put(StyleId.lineBreak); lineBreak = v }
    mutating func set_shape(_ v: Shape) { put(StyleId.shape); shape = v }
    mutating func set_colorFilter(_ v: ColorFilter?) { put(StyleId.colorFilter); colorFilter = v }
    mutating func set_fontFamily(_ v: FontFamily?) { put(StyleId.fontFamily); fontFamily = v }
    mutating func set_textIndent(_ v: TextIndent?) { put(StyleId.textIndent); textIndent = v }
    mutating func set_width(_ v: CGFloat) { put(StyleId.width); put(StyleId.widthFraction, false); width = v; widthFraction = .nan }
    mutating func set_widthFraction(_ v: CGFloat) { put(StyleId.width, false); put(StyleId.widthFraction); widthFraction = v; width = .nan }
    mutating func set_height(_ v: CGFloat) { put(StyleId.height); put(StyleId.heightFraction, false); height = v; heightFraction = .nan }
    mutating func set_heightFraction(_ v: CGFloat) { put(StyleId.height, false); put(StyleId.heightFraction); heightFraction = v; height = .nan }
    mutating func set_borderColor(_ v: Color) { put(StyleId.borderColor); put(StyleId.borderBrush, false); borderColor = v; borderBrush = nil }
    mutating func set_borderBrush(_ v: Brush?) { put(StyleId.borderColor, false); put(StyleId.borderBrush, v != nil); borderBrush = v; borderColor = .unspecified }
    mutating func set_backgroundColor(_ v: Color) { put(StyleId.backgroundColor); put(StyleId.backgroundBrush, false); backgroundColor = v; backgroundBrush = nil }
    mutating func set_backgroundBrush(_ v: Brush?) { put(StyleId.backgroundColor, false); put(StyleId.backgroundBrush, v != nil); backgroundBrush = v; backgroundColor = .unspecified }
    mutating func set_foregroundColor(_ v: Color) { put(StyleId.foregroundColor); put(StyleId.foregroundBrush, false); foregroundColor = v; foregroundBrush = nil }
    mutating func set_foregroundBrush(_ v: Brush?) { put(StyleId.foregroundColor, false); put(StyleId.foregroundBrush, v != nil); foregroundBrush = v; foregroundColor = .unspecified }
    mutating func set_contentColor(_ v: Color) { put(StyleId.contentColor); put(StyleId.contentBrush, false); contentColor = v; contentBrush = nil }
    mutating func set_contentBrush(_ v: Brush?) { put(StyleId.contentColor, false); put(StyleId.contentBrush, v != nil); contentBrush = v; contentColor = .unspecified }
    mutating func set_dropShadow(_ v: Shadows) { put(StyleId.dropShadow, v != .None); dropShadow = v }
    mutating func set_innerShadow(_ v: Shadows) { put(StyleId.innerShadow, v != .None); innerShadow = v }

    mutating func clear(_ ids: UInt64) {
        let empty = StyleableProperties()
        forEachBit(set & ids) { id in
            switch id {
            case StyleId.contentPaddingStart: contentPaddingStart = empty.contentPaddingStart
            case StyleId.contentPaddingEnd: contentPaddingEnd = empty.contentPaddingEnd
            case StyleId.contentPaddingTop: contentPaddingTop = empty.contentPaddingTop
            case StyleId.contentPaddingBottom: contentPaddingBottom = empty.contentPaddingBottom
            case StyleId.externalPaddingStart: externalPaddingStart = empty.externalPaddingStart
            case StyleId.externalPaddingEnd: externalPaddingEnd = empty.externalPaddingEnd
            case StyleId.externalPaddingTop: externalPaddingTop = empty.externalPaddingTop
            case StyleId.externalPaddingBottom: externalPaddingBottom = empty.externalPaddingBottom
            case StyleId.borderWidth: borderWidth = empty.borderWidth
            case StyleId.width: width = empty.width
            case StyleId.height: height = empty.height
            case StyleId.widthFraction: widthFraction = empty.widthFraction
            case StyleId.heightFraction: heightFraction = empty.heightFraction
            case StyleId.left: left = empty.left
            case StyleId.top: top = empty.top
            case StyleId.right: right = empty.right
            case StyleId.bottom: bottom = empty.bottom
            case StyleId.minWidth: minWidth = empty.minWidth
            case StyleId.minHeight: minHeight = empty.minHeight
            case StyleId.maxWidth: maxWidth = empty.maxWidth
            case StyleId.maxHeight: maxHeight = empty.maxHeight
            case StyleId.alpha: alpha = empty.alpha
            case StyleId.scaleX: scaleX = empty.scaleX
            case StyleId.scaleY: scaleY = empty.scaleY
            case StyleId.translationX: translationX = empty.translationX
            case StyleId.translationY: translationY = empty.translationY
            case StyleId.rotationX: rotationX = empty.rotationX
            case StyleId.rotationY: rotationY = empty.rotationY
            case StyleId.rotationZ: rotationZ = empty.rotationZ
            case StyleId.transformOriginX: transformOriginX = empty.transformOriginX
            case StyleId.transformOriginY: transformOriginY = empty.transformOriginY
            case StyleId.clip: clip = empty.clip
            case StyleId.zIndex: zIndex = empty.zIndex
            case StyleId.cameraDistance: cameraDistance = empty.cameraDistance
            case StyleId.backgroundColor: backgroundColor = empty.backgroundColor
            case StyleId.borderColor: borderColor = empty.borderColor
            case StyleId.foregroundColor: foregroundColor = empty.foregroundColor
            case StyleId.contentColor: contentColor = empty.contentColor
            case StyleId.textDecoration: textDecoration = empty.textDecoration
            case StyleId.fontWeight: fontWeight = empty.fontWeight
            case StyleId.fontStyle: fontStyle = empty.fontStyle
            case StyleId.textAlign: textAlign = empty.textAlign
            case StyleId.textDirection: textDirection = empty.textDirection
            case StyleId.baselineShift: baselineShift = empty.baselineShift
            case StyleId.hyphens: hyphens = empty.hyphens
            case StyleId.textMotion: textMotion = empty.textMotion
            case StyleId.fontSynthesis: fontSynthesis = empty.fontSynthesis
            case StyleId.fontSize: fontSize = empty.fontSize
            case StyleId.lineHeight: lineHeight = empty.lineHeight
            case StyleId.letterSpacing: letterSpacing = empty.letterSpacing
            case StyleId.lineBreak: lineBreak = empty.lineBreak
            case StyleId.borderBrush: borderBrush = empty.borderBrush
            case StyleId.backgroundBrush: backgroundBrush = empty.backgroundBrush
            case StyleId.foregroundBrush: foregroundBrush = empty.foregroundBrush
            case StyleId.shape: shape = empty.shape
            case StyleId.colorFilter: colorFilter = empty.colorFilter
            case StyleId.dropShadow: dropShadow = empty.dropShadow
            case StyleId.innerShadow: innerShadow = empty.innerShadow
            case StyleId.contentBrush: contentBrush = empty.contentBrush
            case StyleId.fontFamily: fontFamily = empty.fontFamily
            case StyleId.textIndent: textIndent = empty.textIndent
            default: break
            }
        }
        set &= ~ids
    }

    /// Sets in `target` what is set here, of `ids`.
    func copy(into target: inout StyleableProperties, _ ids: UInt64) {
        forEachBit(set & ids) { id in
            switch id {
            case StyleId.contentPaddingStart: target.set_contentPaddingStart(contentPaddingStart)
            case StyleId.contentPaddingEnd: target.set_contentPaddingEnd(contentPaddingEnd)
            case StyleId.contentPaddingTop: target.set_contentPaddingTop(contentPaddingTop)
            case StyleId.contentPaddingBottom: target.set_contentPaddingBottom(contentPaddingBottom)
            case StyleId.externalPaddingStart: target.set_externalPaddingStart(externalPaddingStart)
            case StyleId.externalPaddingEnd: target.set_externalPaddingEnd(externalPaddingEnd)
            case StyleId.externalPaddingTop: target.set_externalPaddingTop(externalPaddingTop)
            case StyleId.externalPaddingBottom: target.set_externalPaddingBottom(externalPaddingBottom)
            case StyleId.borderWidth: target.set_borderWidth(borderWidth)
            case StyleId.width: target.set_width(width)
            case StyleId.height: target.set_height(height)
            case StyleId.widthFraction: target.set_widthFraction(widthFraction)
            case StyleId.heightFraction: target.set_heightFraction(heightFraction)
            case StyleId.left: target.set_left(left)
            case StyleId.top: target.set_top(top)
            case StyleId.right: target.set_right(right)
            case StyleId.bottom: target.set_bottom(bottom)
            case StyleId.minWidth: target.set_minWidth(minWidth)
            case StyleId.minHeight: target.set_minHeight(minHeight)
            case StyleId.maxWidth: target.set_maxWidth(maxWidth)
            case StyleId.maxHeight: target.set_maxHeight(maxHeight)
            case StyleId.alpha: target.set_alpha(alpha)
            case StyleId.scaleX: target.set_scaleX(scaleX)
            case StyleId.scaleY: target.set_scaleY(scaleY)
            case StyleId.translationX: target.set_translationX(translationX)
            case StyleId.translationY: target.set_translationY(translationY)
            case StyleId.rotationX: target.set_rotationX(rotationX)
            case StyleId.rotationY: target.set_rotationY(rotationY)
            case StyleId.rotationZ: target.set_rotationZ(rotationZ)
            case StyleId.transformOriginX: target.set_transformOriginX(transformOriginX)
            case StyleId.transformOriginY: target.set_transformOriginY(transformOriginY)
            case StyleId.clip: target.set_clip(clip)
            case StyleId.zIndex: target.set_zIndex(zIndex)
            case StyleId.cameraDistance: target.set_cameraDistance(cameraDistance)
            case StyleId.backgroundColor: target.set_backgroundColor(backgroundColor)
            case StyleId.borderColor: target.set_borderColor(borderColor)
            case StyleId.foregroundColor: target.set_foregroundColor(foregroundColor)
            case StyleId.contentColor: target.set_contentColor(contentColor)
            case StyleId.textDecoration: target.set_textDecoration(textDecoration)
            case StyleId.fontWeight: target.set_fontWeight(fontWeight)
            case StyleId.fontStyle: target.set_fontStyle(fontStyle)
            case StyleId.textAlign: target.set_textAlign(textAlign)
            case StyleId.textDirection: target.set_textDirection(textDirection)
            case StyleId.baselineShift: target.set_baselineShift(baselineShift)
            case StyleId.hyphens: target.set_hyphens(hyphens)
            case StyleId.textMotion: target.set_textMotion(textMotion)
            case StyleId.fontSynthesis: target.set_fontSynthesis(fontSynthesis)
            case StyleId.fontSize: target.set_fontSize(fontSize)
            case StyleId.lineHeight: target.set_lineHeight(lineHeight)
            case StyleId.letterSpacing: target.set_letterSpacing(letterSpacing)
            case StyleId.lineBreak: target.set_lineBreak(lineBreak)
            case StyleId.borderBrush: target.set_borderBrush(borderBrush)
            case StyleId.backgroundBrush: target.set_backgroundBrush(backgroundBrush)
            case StyleId.foregroundBrush: target.set_foregroundBrush(foregroundBrush)
            case StyleId.shape: target.set_shape(shape)
            case StyleId.colorFilter: target.set_colorFilter(colorFilter)
            case StyleId.dropShadow: target.set_dropShadow(dropShadow)
            case StyleId.innerShadow: target.set_innerShadow(innerShadow)
            case StyleId.contentBrush: target.set_contentBrush(contentBrush)
            case StyleId.fontFamily: target.set_fontFamily(fontFamily)
            case StyleId.textIndent: target.set_textIndent(textIndent)
            default: break
            }
        }
    }

    private func same(_ id: Int, _ other: StyleableProperties) -> Bool {
        switch id {
        case StyleId.contentPaddingStart: return contentPaddingStart.bitPattern == other.contentPaddingStart.bitPattern
        case StyleId.contentPaddingEnd: return contentPaddingEnd.bitPattern == other.contentPaddingEnd.bitPattern
        case StyleId.contentPaddingTop: return contentPaddingTop.bitPattern == other.contentPaddingTop.bitPattern
        case StyleId.contentPaddingBottom: return contentPaddingBottom.bitPattern == other.contentPaddingBottom.bitPattern
        case StyleId.externalPaddingStart: return externalPaddingStart.bitPattern == other.externalPaddingStart.bitPattern
        case StyleId.externalPaddingEnd: return externalPaddingEnd.bitPattern == other.externalPaddingEnd.bitPattern
        case StyleId.externalPaddingTop: return externalPaddingTop.bitPattern == other.externalPaddingTop.bitPattern
        case StyleId.externalPaddingBottom: return externalPaddingBottom.bitPattern == other.externalPaddingBottom.bitPattern
        case StyleId.borderWidth: return borderWidth.bitPattern == other.borderWidth.bitPattern
        case StyleId.width: return width.bitPattern == other.width.bitPattern
        case StyleId.height: return height.bitPattern == other.height.bitPattern
        case StyleId.widthFraction: return widthFraction.bitPattern == other.widthFraction.bitPattern
        case StyleId.heightFraction: return heightFraction.bitPattern == other.heightFraction.bitPattern
        case StyleId.left: return left.bitPattern == other.left.bitPattern
        case StyleId.top: return top.bitPattern == other.top.bitPattern
        case StyleId.right: return right.bitPattern == other.right.bitPattern
        case StyleId.bottom: return bottom.bitPattern == other.bottom.bitPattern
        case StyleId.minWidth: return minWidth.bitPattern == other.minWidth.bitPattern
        case StyleId.minHeight: return minHeight.bitPattern == other.minHeight.bitPattern
        case StyleId.maxWidth: return maxWidth.bitPattern == other.maxWidth.bitPattern
        case StyleId.maxHeight: return maxHeight.bitPattern == other.maxHeight.bitPattern
        case StyleId.alpha: return alpha.bitPattern == other.alpha.bitPattern
        case StyleId.scaleX: return scaleX.bitPattern == other.scaleX.bitPattern
        case StyleId.scaleY: return scaleY.bitPattern == other.scaleY.bitPattern
        case StyleId.translationX: return translationX.bitPattern == other.translationX.bitPattern
        case StyleId.translationY: return translationY.bitPattern == other.translationY.bitPattern
        case StyleId.rotationX: return rotationX.bitPattern == other.rotationX.bitPattern
        case StyleId.rotationY: return rotationY.bitPattern == other.rotationY.bitPattern
        case StyleId.rotationZ: return rotationZ.bitPattern == other.rotationZ.bitPattern
        case StyleId.transformOriginX: return transformOriginX.bitPattern == other.transformOriginX.bitPattern
        case StyleId.transformOriginY: return transformOriginY.bitPattern == other.transformOriginY.bitPattern
        case StyleId.clip: return clip == other.clip
        case StyleId.zIndex: return zIndex.bitPattern == other.zIndex.bitPattern
        case StyleId.cameraDistance: return cameraDistance.bitPattern == other.cameraDistance.bitPattern
        case StyleId.backgroundColor: return sameColor(backgroundColor, other.backgroundColor)
        case StyleId.borderColor: return sameColor(borderColor, other.borderColor)
        case StyleId.foregroundColor: return sameColor(foregroundColor, other.foregroundColor)
        case StyleId.contentColor: return sameColor(contentColor, other.contentColor)
        case StyleId.textDecoration: return textDecoration == other.textDecoration
        case StyleId.fontWeight: return fontWeight == other.fontWeight
        case StyleId.fontStyle: return fontStyle == other.fontStyle
        case StyleId.textAlign: return textAlign == other.textAlign
        case StyleId.textDirection: return textDirection == other.textDirection
        case StyleId.baselineShift: return baselineShift == other.baselineShift
        case StyleId.hyphens: return hyphens == other.hyphens
        case StyleId.textMotion: return textMotion == other.textMotion
        case StyleId.fontSynthesis: return fontSynthesis == other.fontSynthesis
        case StyleId.fontSize: return fontSize == other.fontSize
        case StyleId.lineHeight: return lineHeight == other.lineHeight
        case StyleId.letterSpacing: return letterSpacing == other.letterSpacing
        case StyleId.lineBreak: return lineBreak == other.lineBreak
        case StyleId.borderBrush: return borderBrush == other.borderBrush
        case StyleId.backgroundBrush: return backgroundBrush == other.backgroundBrush
        case StyleId.foregroundBrush: return foregroundBrush == other.foregroundBrush
        case StyleId.shape: return shape == other.shape
        case StyleId.colorFilter: return colorFilter == other.colorFilter
        case StyleId.dropShadow: return dropShadow == other.dropShadow
        case StyleId.innerShadow: return innerShadow == other.innerShadow
        case StyleId.contentBrush: return contentBrush == other.contentBrush
        case StyleId.fontFamily: return fontFamily == other.fontFamily
        case StyleId.textIndent: return textIndent == other.textIndent
        default: return true
        }
    }

    /// The ids of `filter` that are set in only one of the two, or set to different values.
    func diffSet(_ other: StyleableProperties, _ filter: UInt64 = ~0) -> UInt64 {
        var result = (set ^ other.set) & filter
        forEachBit(set & other.set & filter) { id in if !same(id, other) { result |= bit(id) } }
        return result
    }

    /// The phases that have to run again.
    func diff(_ other: StyleableProperties, _ filterFlags: Int = PhaseFlagMask) -> Int {
        let changes = diffSet(other, propertiesFor(flags: filterFlags))
        var phases = phaseFlagsOf(changes)
        if filterFlags & (LayerFlag | DrawFlag) != 0 && changes & bit(StyleId.shape) != 0 {
            if hasLayerProperties || other.hasLayerProperties { phases |= LayerFlag }
        }
        return phases
    }
    var hasLayerProperties: Bool { self.set & LayerProperties != 0 }
    var phaseFlags: Int { phaseFlagsOf(set) }
}

private func sameColor(_ a: Color, _ b: Color) -> Bool { a == b || !a.isSpecified && !b.isSpecified }

/// Sets in `result` the values of `ids` between `a` and `b`, each at the time of its animation.
func lerp(_ a: StyleableProperties, _ b: StyleableProperties, _ animations: StyleableAnimations, _ ids: UInt64,
          _ result: inout StyleableProperties) {
    let effective = favorBrushesOverColors((a.set | b.set) & widenColorsAndBrushes(ids))
    forEachBit(effective) { id in
        // A colour moves by the time of its brush.
        var timeId = id
        for (color, brush) in colorBrushPairs where color == id { timeId = brush }
        let t = animations.time(of: timeId)
        func number(_ x: CGFloat, _ y: CGFloat) -> CGFloat { x + (y - x) * CGFloat(t) }
        func maybeNan(_ x: CGFloat, _ y: CGFloat) -> CGFloat { x.isNaN ? y : y.isNaN ? x : number(x, y) }
        func pick<V>(_ x: V, _ y: V) -> V { !a.has(id) ? y : !b.has(id) ? x : t < 0.5 ? x : y }
        func brush(_ x: Brush?, _ xColor: Color, _ y: Brush?, _ yColor: Color) -> Brush? {
            if x == nil && y == nil { return nil }
            return styleLerp(x ?? .solid(xColor.isSpecified ? xColor : .clear), y ?? .solid(yColor.isSpecified ? yColor : .clear), t)
        }
        switch id {
        case StyleId.contentPaddingStart: result.set_contentPaddingStart(number(a.contentPaddingStart, b.contentPaddingStart))
        case StyleId.contentPaddingEnd: result.set_contentPaddingEnd(number(a.contentPaddingEnd, b.contentPaddingEnd))
        case StyleId.contentPaddingTop: result.set_contentPaddingTop(number(a.contentPaddingTop, b.contentPaddingTop))
        case StyleId.contentPaddingBottom: result.set_contentPaddingBottom(number(a.contentPaddingBottom, b.contentPaddingBottom))
        case StyleId.borderWidth: result.set_borderWidth(number(a.borderWidth, b.borderWidth))
        case StyleId.alpha: result.set_alpha(number(a.alpha, b.alpha))
        case StyleId.scaleX: result.set_scaleX(number(a.scaleX, b.scaleX))
        case StyleId.scaleY: result.set_scaleY(number(a.scaleY, b.scaleY))
        case StyleId.translationX: result.set_translationX(number(a.translationX, b.translationX))
        case StyleId.translationY: result.set_translationY(number(a.translationY, b.translationY))
        case StyleId.rotationX: result.set_rotationX(number(a.rotationX, b.rotationX))
        case StyleId.rotationY: result.set_rotationY(number(a.rotationY, b.rotationY))
        case StyleId.rotationZ: result.set_rotationZ(number(a.rotationZ, b.rotationZ))
        case StyleId.transformOriginX: result.set_transformOriginX(number(a.transformOriginX, b.transformOriginX))
        case StyleId.transformOriginY: result.set_transformOriginY(number(a.transformOriginY, b.transformOriginY))
        case StyleId.zIndex: result.set_zIndex(number(a.zIndex, b.zIndex))
        case StyleId.externalPaddingStart: result.set_externalPaddingStart(maybeNan(a.externalPaddingStart, b.externalPaddingStart))
        case StyleId.externalPaddingEnd: result.set_externalPaddingEnd(maybeNan(a.externalPaddingEnd, b.externalPaddingEnd))
        case StyleId.externalPaddingTop: result.set_externalPaddingTop(maybeNan(a.externalPaddingTop, b.externalPaddingTop))
        case StyleId.externalPaddingBottom: result.set_externalPaddingBottom(maybeNan(a.externalPaddingBottom, b.externalPaddingBottom))
        case StyleId.width: result.set_width(maybeNan(a.width, b.width))
        case StyleId.height: result.set_height(maybeNan(a.height, b.height))
        case StyleId.widthFraction: result.set_widthFraction(maybeNan(a.widthFraction, b.widthFraction))
        case StyleId.heightFraction: result.set_heightFraction(maybeNan(a.heightFraction, b.heightFraction))
        case StyleId.left: result.set_left(maybeNan(a.left, b.left))
        case StyleId.top: result.set_top(maybeNan(a.top, b.top))
        case StyleId.right: result.set_right(maybeNan(a.right, b.right))
        case StyleId.bottom: result.set_bottom(maybeNan(a.bottom, b.bottom))
        case StyleId.minWidth: result.set_minWidth(maybeNan(a.minWidth, b.minWidth))
        case StyleId.minHeight: result.set_minHeight(maybeNan(a.minHeight, b.minHeight))
        case StyleId.maxWidth: result.set_maxWidth(maybeNan(a.maxWidth, b.maxWidth))
        case StyleId.maxHeight: result.set_maxHeight(maybeNan(a.maxHeight, b.maxHeight))
        case StyleId.borderColor: result.set_borderColor(styleLerp(a.borderColor, b.borderColor, t))
        case StyleId.borderBrush: result.set_borderBrush(brush(a.borderBrush, a.borderColor, b.borderBrush, b.borderColor))
        case StyleId.backgroundColor: result.set_backgroundColor(styleLerp(a.backgroundColor, b.backgroundColor, t))
        case StyleId.backgroundBrush: result.set_backgroundBrush(brush(a.backgroundBrush, a.backgroundColor, b.backgroundBrush, b.backgroundColor))
        case StyleId.foregroundColor: result.set_foregroundColor(styleLerp(a.foregroundColor, b.foregroundColor, t))
        case StyleId.foregroundBrush: result.set_foregroundBrush(brush(a.foregroundBrush, a.foregroundColor, b.foregroundBrush, b.foregroundColor))
        case StyleId.contentColor: result.set_contentColor(styleLerp(a.contentColor, b.contentColor, t))
        case StyleId.contentBrush: result.set_contentBrush(brush(a.contentBrush, a.contentColor, b.contentBrush, b.contentColor))
        case StyleId.clip: result.set_clip(t < 0.5 ? a.clip : b.clip)
        case StyleId.shape: result.set_shape(styleLerp(a.shape, b.shape, t))
        case StyleId.dropShadow: result.set_dropShadow(styleLerp(a.dropShadow, b.dropShadow, t))
        case StyleId.innerShadow: result.set_innerShadow(styleLerp(a.innerShadow, b.innerShadow, t))
        case StyleId.colorFilter: result.set_colorFilter(styleLerp(a.colorFilter, b.colorFilter, t))
        case StyleId.textDecoration: result.set_textDecoration(pick(a.textDecoration, b.textDecoration))
        case StyleId.fontWeight: result.set_fontWeight(pick(a.fontWeight, b.fontWeight))
        case StyleId.fontStyle: result.set_fontStyle(pick(a.fontStyle, b.fontStyle))
        case StyleId.textAlign: result.set_textAlign(pick(a.textAlign, b.textAlign))
        case StyleId.textDirection: result.set_textDirection(pick(a.textDirection, b.textDirection))
        case StyleId.baselineShift: result.set_baselineShift(pick(a.baselineShift, b.baselineShift))
        case StyleId.hyphens: result.set_hyphens(pick(a.hyphens, b.hyphens))
        case StyleId.textMotion: result.set_textMotion(pick(a.textMotion, b.textMotion))
        case StyleId.fontSynthesis: result.set_fontSynthesis(pick(a.fontSynthesis, b.fontSynthesis))
        case StyleId.fontSize: result.set_fontSize(pick(a.fontSize, b.fontSize))
        case StyleId.lineHeight: result.set_lineHeight(pick(a.lineHeight, b.lineHeight))
        case StyleId.letterSpacing: result.set_letterSpacing(pick(a.letterSpacing, b.letterSpacing))
        case StyleId.lineBreak: result.set_lineBreak(pick(a.lineBreak, b.lineBreak))
        case StyleId.fontFamily: result.set_fontFamily(pick(a.fontFamily, b.fontFamily))
        case StyleId.textIndent: result.set_textIndent(pick(a.textIndent, b.textIndent))
        default: break
        }
    }
}

/// `ColorFilter.lighting`'s matrix: a factor and a sum for each of red, green and blue.
private func isLighting(_ f: ColorFilter) -> Bool {
    let v = f.matrix.values
    return f.tint == nil && v[18] == 1 && [1, 2, 3, 5, 7, 8, 10, 11, 13, 15, 16, 17, 19].allSatisfy { v[$0] == 0 }
}

/// Two tints blend their colours, two lighting filters their matrices; any other filters change half way.
private func styleLerp(_ a: ColorFilter?, _ b: ColorFilter?, _ t: Float) -> ColorFilter? {
    if let a, let b, let x = a.tint, let y = b.tint {
        return ColorFilter.tint(styleLerp(x, y, t), blendMode: t <= 0.5 ? a.blendMode : b.blendMode)
    }
    if let a, let b, isLighting(a), isLighting(b) {
        return .colorMatrix(ColorMatrix(zip(a.matrix.values, b.matrix.values).map { $0 + ($1 - $0) * t }))
    }
    return t <= 0.5 ? a : b
}

/// Rounded, cut and continuous corners move to others of their family; a rectangle has corners of radius 0, a circle of 50 %.
func styleLerp(_ a: Shape, _ b: Shape, _ t: Float) -> Shape {
    if t == 0 { return a }
    if t == 1 { return b }
    func half() -> Shape { t < 0.5 ? a : b }
    let f = CGFloat(t)
    func mix(_ x: CGFloat, _ y: CGFloat) -> CGFloat { max(0, x + (y - x) * f) }
    typealias Corners = (ts: CGFloat, te: CGFloat, be: CGFloat, bs: CGFloat)
    enum Family: Equatable { case rounded(Bool), cut(Bool), continuous }
    func read(_ s: Shape) -> (Family?, Corners, percent: Bool)? {
        switch s.kind {
        case .rectangle: return (nil, (0, 0, 0, 0), false)
        case .circle: return (.rounded(false), (50, 50, 50, 50), true)
        case let .rounded(ts, te, be, bs, percent, absolute): return (.rounded(absolute), (ts, te, be, bs), percent)
        case let .cut(ts, te, be, bs, percent, absolute): return (.cut(absolute), (ts, te, be, bs), percent)
        case let .continuous(r, percent): return (.continuous, (r, r, r, r), percent)
        default: return nil
        }
    }
    guard let x = read(a), let y = read(b), let family = x.0 ?? y.0, x.0 ?? family == y.0 ?? family,
          x.percent == y.percent || x.0 == nil || y.0 == nil else { return half() }
    let percent = x.0 == nil ? y.percent : x.percent
    let c: Corners = (mix(x.1.ts, y.1.ts), mix(x.1.te, y.1.te), mix(x.1.be, y.1.be), mix(x.1.bs, y.1.bs))
    switch family {
    case .rounded(let absolute):
        return Shape(kind: .rounded(topStart: c.ts, topEnd: c.te, bottomEnd: c.be, bottomStart: c.bs, percent: percent, absolute: absolute))
    case .cut(let absolute):
        return Shape(kind: .cut(topStart: c.ts, topEnd: c.te, bottomEnd: c.be, bottomStart: c.bs, percent: percent, absolute: absolute))
    case .continuous: return Shape(kind: .continuous(radius: c.ts, percent: percent))
    }
}
#endif
