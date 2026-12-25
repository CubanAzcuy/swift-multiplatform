/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */

/// What `PreviewSettings` come to, without a screen: what `PreviewHost` changes. Nil means "as the host has it".
public struct PreviewEnvironment: Hashable, Sendable {
    /// The screen size `LocalConfiguration` reports.
    public var screenWidthDp, screenHeightDp: Float?
    /// The size the preview is given. Nil: as large as its content.
    public var widthDp, heightDp: Float?
    public var density: Float?
    public var fontScale: Float
    public var isNightMode: Bool?
    /// The locale as `LocalConfiguration` reports it, `"ar_XB"`.
    public var localeIdentifier: String?
    public var isRightToLeft: Bool?
    public var showBackground: Bool
}

public extension PreviewSettings {
    var environment: PreviewEnvironment {
        // The system's UI is drawn on a whole screen: with no device named, the reference phone's.
        let device = Devices.parse(self.device.isEmpty && showSystemUi ? Devices.PHONE : self.device)
        let width = widthDp > 0 ? Float(widthDp) : nil, height = heightDp > 0 ? Float(heightDp) : nil
        // "fr-rFR" is Android's way to write a region in resource names.
        // Also the "b+ar+EG" form.
        let parts = (locale.hasPrefix("b+") ? String(locale.dropFirst(2)) : locale).split { $0 == "-" || $0 == "_" || $0 == "+" }.map { part in
            part.count == 3 && part.first == "r" && part.dropFirst().allSatisfy(\.isUppercase) ? String(part.dropFirst()) : String(part)
        }
        var rightToLeft: Bool?
        if let language = parts.first {
            let script = parts.dropFirst().first { $0.count == 4 }
            let languages: Set<String> = ["ar", "ckb", "dv", "fa", "he", "iw", "ji", "ps", "sd", "ug", "ur", "yi"]
            // "XB" is Android's pseudo locale for right to left.
            rightToLeft = parts.contains("XB") || (script.map { $0 == "Arab" || $0 == "Hebr" || $0 == "Thaa" } ?? languages.contains(language.lowercased()))
        }
        return PreviewEnvironment(
            screenWidthDp: width ?? device?.widthDp, screenHeightDp: height ?? device?.heightDp,
            widthDp: width ?? (showSystemUi ? device?.widthDp : nil), heightDp: height ?? (showSystemUi ? device?.heightDp : nil),
            density: device?.density, fontScale: fontScale > 0 ? fontScale : 1, isNightMode: uiMode.isNightMode,
            localeIdentifier: parts.isEmpty ? nil : parts.joined(separator: "_"), isRightToLeft: rightToLeft,
            showBackground: showBackground || showSystemUi)
    }
}
