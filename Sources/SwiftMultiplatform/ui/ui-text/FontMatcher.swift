/*
 * Copyright 2020 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 *
 * Modified for SwiftMultiplatform: translated to Swift; a list of faces only.
 */
#if canImport(UIKit) || os(Android) || os(Linux)

/// The faces that fit a weight and style, by the CSS rules.
struct FontMatcher {
    func matchFont(_ fontList: [Font], _ fontWeight: FontWeight, _ fontStyle: FontStyle) -> [Font] {
        let exact = fontList.filter { $0.weight == fontWeight && $0.style == fontStyle }
        if !exact.isEmpty { return exact }
        let styled = fontList.filter { $0.style == fontStyle }
        let fonts = styled.isEmpty ? fontList : styled
        if fontWeight < .normal { return closest(fonts, fontWeight, preferBelow: true) }
        if fontWeight > .medium { return closest(fonts, fontWeight, preferBelow: false) }
        let near = closest(fonts, fontWeight, preferBelow: false, maxSearchRange: .medium)
        return near.isEmpty ? closest(fonts, fontWeight, preferBelow: false, minSearchRange: .medium) : near
    }

    private func closest(_ fonts: [Font], _ fontWeight: FontWeight, preferBelow: Bool,
                         minSearchRange: FontWeight? = nil, maxSearchRange: FontWeight? = nil) -> [Font] {
        var above: FontWeight?, below: FontWeight?
        for font in fonts {
            let w = font.weight
            if let low = minSearchRange, w < low { continue }
            if let high = maxSearchRange, w > high { continue }
            if w < fontWeight {
                if below == nil || w > below! { below = w }
            } else if w > fontWeight {
                if above == nil || w < above! { above = w }
            } else {
                above = w; below = w
                break
            }
        }
        let best = preferBelow ? below ?? above : above ?? below
        return fonts.filter { $0.weight == best }
    }
}
#endif
