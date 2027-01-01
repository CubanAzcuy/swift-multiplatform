// SPDX-License-Identifier: Apache-2.0
// Linux has no wallpaper colours: the dynamic schemes are made from the desktop's accent, the way Material You's "tonal spot"
// makes them from one colour.
#if os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatform

/// One hue and chroma, asked for a tone.
private struct Ramp {
    let hue, chroma: Float
    func callAsFunction(_ lstar: Float) -> Color { Color(Cam.getInt(hue: hue, chroma: chroma, lstar: lstar)) }
}

/// The last palette made and its accent: a theme asks for it in every composition.
nonisolated(unsafe) private var accentPalette: (accent: UInt32, palette: TonalPalette)?    // the UI thread's

func desktopTonalPalette(_ accent: Color) -> TonalPalette {
    let argb = accent.toArgb()
    if let made = accentPalette, made.accent == argb { return made.palette }
    let seed = Cam.fromInt(argb), hue = seed.hue, third = (hue + 60).truncatingRemainder(dividingBy: 360)
    // A grey accent stays grey; any other gets the chroma of its role.
    let grey = seed.chroma < 5
    let primary: Float = grey ? seed.chroma : 36, secondary: Float = grey ? seed.chroma : 16, tertiary: Float = grey ? seed.chroma : 24
    let neutral: Float = grey ? 0 : 6, variant: Float = grey ? 0 : 8
    let n = Ramp(hue: hue, chroma: neutral), v = Ramp(hue: hue, chroma: variant), p = Ramp(hue: hue, chroma: primary)
    let s = Ramp(hue: hue, chroma: secondary), t = Ramp(hue: third, chroma: tertiary)
    let palette = TonalPalette(
        neutral100: n(100), neutral99: n(99), neutral98: n(98), neutral96: n(96), neutral95: n(95), neutral94: n(94), neutral92: n(92),
        neutral90: n(90), neutral87: n(87), neutral80: n(80), neutral70: n(70), neutral60: n(60), neutral50: n(50), neutral40: n(40),
        neutral30: n(30), neutral24: n(24), neutral22: n(22), neutral20: n(20), neutral17: n(17), neutral12: n(12), neutral10: n(10),
        neutral6: n(6), neutral4: n(4), neutral0: n(0),
        neutralVariant100: v(100), neutralVariant99: v(99), neutralVariant98: v(98), neutralVariant96: v(96), neutralVariant95: v(95),
        neutralVariant94: v(94), neutralVariant92: v(92), neutralVariant90: v(90), neutralVariant87: v(87), neutralVariant80: v(80),
        neutralVariant70: v(70), neutralVariant60: v(60), neutralVariant50: v(50), neutralVariant40: v(40), neutralVariant30: v(30),
        neutralVariant24: v(24), neutralVariant22: v(22), neutralVariant20: v(20), neutralVariant17: v(17), neutralVariant12: v(12),
        neutralVariant10: v(10), neutralVariant6: v(6), neutralVariant4: v(4), neutralVariant0: v(0),
        primary100: p(100), primary99: p(99), primary95: p(95), primary90: p(90), primary80: p(80), primary70: p(70), primary60: p(60),
        primary50: p(50), primary40: p(40), primary30: p(30), primary20: p(20), primary10: p(10), primary0: p(0),
        secondary100: s(100), secondary99: s(99), secondary95: s(95), secondary90: s(90), secondary80: s(80), secondary70: s(70),
        secondary60: s(60), secondary50: s(50), secondary40: s(40), secondary30: s(30), secondary20: s(20), secondary10: s(10),
        secondary0: s(0),
        tertiary100: t(100), tertiary99: t(99), tertiary95: t(95), tertiary90: t(90), tertiary80: t(80), tertiary70: t(70),
        tertiary60: t(60), tertiary50: t(50), tertiary40: t(40), tertiary30: t(30), tertiary20: t(20), tertiary10: t(10),
        tertiary0: t(0))
    accentPalette = (argb, palette)
    return palette
}
#endif
