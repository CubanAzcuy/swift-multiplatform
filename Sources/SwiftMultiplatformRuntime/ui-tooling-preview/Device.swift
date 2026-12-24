/*
 * Copyright 2020 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift. The sizes of the named devices are from Android Studio's device definitions, the parser of
// device strings is ours, and `IPHONE`, `IPAD`, `MAC`, `APPLE_TV` and `LINUX` are ours.

/// List with the pre-defined devices available to be used in the preview.
public enum Devices {
    public static let DEFAULT = ""
    public static let NEXUS_7 = "id:Nexus 7"
    public static let NEXUS_7_2013 = "id:Nexus 7 2013"
    public static let NEXUS_5 = "id:Nexus 5"
    public static let NEXUS_6 = "id:Nexus 6"
    public static let NEXUS_9 = "id:Nexus 9"
    public static let NEXUS_10 = "name:Nexus 10"
    public static let NEXUS_5X = "id:Nexus 5X"
    public static let NEXUS_6P = "id:Nexus 6P"
    public static let PIXEL_C = "id:pixel_c"
    public static let PIXEL = "id:pixel"
    public static let PIXEL_XL = "id:pixel_xl"
    public static let PIXEL_2 = "id:pixel_2"
    public static let PIXEL_2_XL = "id:pixel_2_xl"
    public static let PIXEL_3 = "id:pixel_3"
    public static let PIXEL_3_XL = "id:pixel_3_xl"
    public static let PIXEL_3A = "id:pixel_3a"
    public static let PIXEL_3A_XL = "id:pixel_3a_xl"
    public static let PIXEL_4 = "id:pixel_4"
    public static let PIXEL_4_XL = "id:pixel_4_xl"
    public static let PIXEL_4A = "id:pixel_4a"
    public static let PIXEL_5 = "id:pixel_5"
    public static let PIXEL_6 = "id:pixel_6"
    public static let PIXEL_6_PRO = "id:pixel_6_pro"
    public static let PIXEL_6A = "id:pixel_6a"
    public static let PIXEL_7 = "id:pixel_7"
    public static let PIXEL_7_PRO = "id:pixel_7_pro"
    public static let PIXEL_7A = "id:pixel_7a"
    public static let PIXEL_8 = "id:pixel_8"
    public static let PIXEL_8_PRO = "id:pixel_8_pro"
    public static let PIXEL_8A = "id:pixel_8a"
    public static let PIXEL_9 = "id:pixel_9"
    public static let PIXEL_9_PRO = "id:pixel_9_pro"
    public static let PIXEL_9_PRO_FOLD = "id:pixel_9_pro_fold"
    public static let PIXEL_9_PRO_XL = "id:pixel_9_pro_xl"
    public static let PIXEL_9A = "id:pixel_9a"
    public static let PIXEL_10 = "id:pixel_10"
    public static let PIXEL_10_PRO = "id:pixel_10_pro"
    public static let PIXEL_10_PRO_FOLD = "id:pixel_10_pro_fold"
    public static let PIXEL_10_PRO_XL = "id:pixel_10_pro_xl"
    public static let PIXEL_10A = "id:pixel_10a"
    public static let PIXEL_11_PRO_FOLD = "id:pixel_11_pro_fold"
    public static let PIXEL_FOLD = "id:pixel_fold"
    public static let PIXEL_TABLET = "id:pixel_tablet"
    public static let AUTOMOTIVE_1024p = "id:automotive_1024p_landscape"
    public static let WEAR_OS_LARGE_ROUND = "id:wearos_large_round"
    public static let WEAR_OS_SMALL_ROUND = "id:wearos_small_round"
    public static let WEAR_OS_SQUARE = "id:wearos_square"
    public static let WEAR_OS_RECT = "id:wearos_rect"
    public static let PHONE = "spec:width=411dp,height=891dp,windowPosture=flat,pointerPrecision=coarse,keyboardKind=none,hasCamera=true,hasMicrophone=true,viewingDistance=near"
    public static let FOLDABLE = "spec:width=673dp,height=841dp,windowPosture=tabletop,pointerPrecision=coarse,keyboardKind=none,hasCamera=true,hasMicrophone=true,viewingDistance=near"
    public static let TABLET = "spec:width=1280dp,height=800dp,dpi=240,windowPosture=flat,pointerPrecision=coarse,keyboardKind=none,hasCamera=true,hasMicrophone=true,viewingDistance=medium"
    public static let DESKTOP = "spec:width=1920dp,height=1080dp,dpi=160,windowPosture=flat,pointerPrecision=fine,keyboardKind=physical,hasCamera=true,hasMicrophone=true,viewingDistance=medium"
    public static let TV_720p = "spec:width=1280dp,height=720dp,windowPosture=flat,pointerPrecision=none,keyboardKind=none,hasCamera=false,hasMicrophone=true,viewingDistance=far"
    public static let TV_1080p = "spec:width=1920dp,height=1080dp,windowPosture=flat,pointerPrecision=none,keyboardKind=none,hasCamera=false,hasMicrophone=true,viewingDistance=far"

    // Ours, for @PreviewPlatforms.
    public static let IPHONE = "spec:width=402dp,height=874dp,dpi=480"
    public static let IPAD = "spec:width=820dp,height=1180dp,dpi=320"
    public static let MAC = "spec:width=1280dp,height=800dp,dpi=320"
    public static let APPLE_TV = "spec:width=1920dp,height=1080dp,dpi=320"
    public static let LINUX = "spec:width=1280dp,height=800dp,dpi=160"

    /// The size and density a device string stands for. Nil for an empty, unknown or malformed one.
    /// A `spec:` takes `width` and `height` (with `dp` or `px`), `dpi` (420 when not given), `orientation` (`portrait` or `landscape`, which
    /// turns the size to match) and `parent` (a device id whose values are the starting point). Its other keys are ignored.
    public static func parse(_ device: String) -> PreviewDevice? {
        if device.hasPrefix("id:") { return known[String(device.dropFirst(3))] }
        if device.hasPrefix("name:") {
            let name = String(device.dropFirst(5))
            return known[names[name] ?? name]
        }
        guard device.hasPrefix("spec:") else { return nil }
        var values: [String: String] = [:]
        for part in device.dropFirst(5).split(separator: ",", omittingEmptySubsequences: false) {
            let pair = part.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false).map(trimmed)
            guard pair.count == 2, !pair[0].isEmpty, !pair[1].isEmpty, values[pair[0]] == nil else { return nil }
            values[pair[0]] = pair[1]
        }
        var parent: PreviewDevice?
        if let id = values["parent"] {
            guard let found = known[id] else { return nil }
            parent = found
        }
        var dpi = parent?.dpi ?? 420
        if let text = values["dpi"] {
            guard let n = Int(text), n > 0 else { return nil }
            dpi = n
        }
        /// A length in dp; nil when it isn't one.
        func length(_ text: String) -> Float? {
            let number = text.dropLast(2)
            guard let n = Float(String(number)), n > 0, n.isFinite else { return nil }
            if text.hasSuffix("dp") { return n }
            if text.hasSuffix("px") { return n * 160 / Float(dpi) }
            return nil
        }
        var width = parent?.widthDp, height = parent?.heightDp
        if let text = values["width"] { guard let n = length(text) else { return nil }; width = n }
        if let text = values["height"] { guard let n = length(text) else { return nil }; height = n }
        guard var w = width, var h = height else { return nil }
        switch values["orientation"] {
        case nil: break
        case "portrait": if w > h { swap(&w, &h) }
        case "landscape": if h > w { swap(&w, &h) }
        default: return nil
        }
        return PreviewDevice(widthDp: w, heightDp: h, dpi: dpi)
    }

    private static func trimmed(_ s: Substring) -> String {
        var s = s
        while s.first == " " { s = s.dropFirst() }
        while s.last == " " { s = s.dropLast() }
        return String(s)
    }

    /// `name:` takes the name Android Studio shows, where it differs from the id.
    private static let names: [String: String] = [
        "Nexus 7 (2012)": "Nexus 7", "Pixel C": "pixel_c", "Pixel": "pixel", "Pixel XL": "pixel_xl", "Pixel 2": "pixel_2", "Pixel 2 XL": "pixel_2_xl",
        "Pixel 3": "pixel_3", "Pixel 3 XL": "pixel_3_xl", "Pixel 3a": "pixel_3a", "Pixel 3a XL": "pixel_3a_xl", "Pixel 4": "pixel_4",
        "Pixel 4 XL": "pixel_4_xl", "Pixel 4a": "pixel_4a", "Pixel 5": "pixel_5", "Pixel 6": "pixel_6", "Pixel 6 Pro": "pixel_6_pro",
        "Pixel 6a": "pixel_6a", "Pixel 7": "pixel_7", "Pixel 7 Pro": "pixel_7_pro", "Pixel 7a": "pixel_7a", "Pixel 8": "pixel_8",
        "Pixel 8 Pro": "pixel_8_pro", "Pixel 8a": "pixel_8a", "Pixel 9": "pixel_9", "Pixel 9 Pro": "pixel_9_pro",
        "Pixel 9 Pro XL": "pixel_9_pro_xl", "Pixel 9 Pro Fold": "pixel_9_pro_fold", "Pixel 9a": "pixel_9a", "Pixel 10": "pixel_10",
        "Pixel 10 Pro": "pixel_10_pro", "Pixel 10 Pro XL": "pixel_10_pro_xl", "Pixel 10 Pro Fold": "pixel_10_pro_fold",
        "Pixel 10a": "pixel_10a", "Pixel Fold": "pixel_fold", "Pixel Tablet": "pixel_tablet",
    ]

    /// By id, as they stand by default (tablets and foldables lie on their side). `PIXEL_11_PRO_FOLD` isn't here: its size isn't known to us.
    private static let known: [String: PreviewDevice] = {
        func d(_ width: Float, _ height: Float, _ dpi: Int) -> PreviewDevice { PreviewDevice(widthDp: width, heightDp: height, dpi: dpi) }
        return [
            "Nexus 7": d(601, 962, 213), "Nexus 7 2013": d(600, 960, 320), "Nexus 5": d(360, 640, 480), "Nexus 6": d(411, 731, 560),
            "Nexus 9": d(1024, 768, 320), "Nexus 10": d(1280, 800, 320), "Nexus 5X": d(411, 731, 420), "Nexus 6P": d(411, 731, 560),
            "pixel_c": d(1280, 900, 320), "pixel": d(411, 731, 420), "pixel_xl": d(411, 731, 560), "pixel_2": d(411, 731, 420),
            "pixel_2_xl": d(411, 823, 560), "pixel_3": d(393, 785, 440), "pixel_3_xl": d(411, 846, 560), "pixel_3a": d(393, 807, 440),
            "pixel_3a_xl": d(432, 864, 400), "pixel_4": d(393, 829, 440), "pixel_4_xl": d(411, 869, 560), "pixel_4a": d(393, 851, 440),
            "pixel_5": d(393, 851, 440), "pixel_6": d(411, 914, 420), "pixel_6_pro": d(411, 891, 560), "pixel_6a": d(411, 914, 420),
            "pixel_7": d(411, 914, 420), "pixel_7_pro": d(411, 891, 560), "pixel_7a": d(411, 914, 420), "pixel_8": d(411, 914, 420),
            "pixel_8_pro": d(448, 997, 480), "pixel_8a": d(411, 914, 420), "pixel_9": d(411, 923, 420), "pixel_9_pro": d(427, 952, 480),
            "pixel_9_pro_fold": d(852, 883, 390), "pixel_9_pro_xl": d(448, 997, 480), "pixel_9a": d(411, 923, 420),
            "pixel_10": d(411, 923, 420), "pixel_10_pro": d(427, 952, 480), "pixel_10_pro_fold": d(852, 883, 390),
            "pixel_10_pro_xl": d(448, 997, 480), "pixel_10a": d(411, 923, 420), "pixel_fold": d(841, 701, 420),
            "pixel_tablet": d(1280, 800, 320), "automotive_1024p_landscape": d(1024, 768, 160),
            "wearos_large_round": d(227, 227, 320), "wearos_small_round": d(192, 192, 320), "wearos_square": d(180, 180, 320),
            "wearos_rect": d(201, 238, 320),
        ]
    }()
}

/// A device as far as a preview needs it.
public struct PreviewDevice: Hashable, Sendable {
    public var widthDp, heightDp: Float
    public var dpi: Int
    public init(widthDp: Float, heightDp: Float, dpi: Int) { self.widthDp = widthDp; self.heightDp = heightDp; self.dpi = dpi }
    /// Pixels in a dp.
    public var density: Float { Float(dpi) / 160 }
}
