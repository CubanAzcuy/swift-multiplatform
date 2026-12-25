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
// Modified for SwiftMultiplatform: translated to Swift. A key that a USB keyboard has is numbered by its HID usage, as UIKit does; the others are
// Android's key codes from 0x10000 on, and an Apple device never sends them. Made by a script from Key.android.kt.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// A key of a keyboard, a remote or the device itself.
public struct Key: Hashable, CustomStringConvertible {
    public let keyCode: Int
    /// A key by its HID usage number (`keyCode`), as the constants are.
    init(usage: Int) { keyCode = usage }
    /// Compose's `Key(nativeKeyCode)`: the platform's own number, on Android and Linux android.view.KeyEvent's KEYCODE_.
    public init(_ nativeKeyCode: Int) {
        #if os(Android) || os(Linux)
        self = nativeKeyCode < 0 ? Key(usage: nativeKeyCode) : Key.android(Int32(truncatingIfNeeded: nativeKeyCode))
        #else
        keyCode = nativeKeyCode
        #endif
    }
    init(_ hid: UIKeyboardHIDUsage) { keyCode = hid.rawValue }
    private init(android code: Int) { keyCode = 0x10000 + code }
    public var description: String { "Key(\(keyCode))" }

    public static let Unknown = Key(android: 0), SoftLeft = Key(android: 1), SoftRight = Key(android: 2), SystemHome = Key(android: 3)
    public static let Back = Key(android: 4), Help = Key(usage: 117), NavigatePrevious = Key(android: 260), NavigateNext = Key(android: 261)
    public static let NavigateIn = Key(android: 262), NavigateOut = Key(android: 263), SystemNavigationUp = Key(android: 280)
    public static let SystemNavigationDown = Key(android: 281), SystemNavigationLeft = Key(android: 282), SystemNavigationRight = Key(android: 283)
    public static let Call = Key(android: 5), EndCall = Key(android: 6), DirectionUp = Key(usage: 82), DirectionDown = Key(usage: 81), DirectionLeft = Key(usage: 80)
    public static let DirectionRight = Key(usage: 79), DirectionCenter = Key(android: 23), DirectionUpLeft = Key(android: 268)
    public static let DirectionDownLeft = Key(android: 269), DirectionUpRight = Key(android: 270), DirectionDownRight = Key(android: 271)
    public static let VolumeUp = Key(usage: 128), VolumeDown = Key(usage: 129), Power = Key(android: 26), Camera = Key(android: 27), Clear = Key(android: 28)
    public static let Zero = Key(usage: 39), One = Key(usage: 30), Two = Key(usage: 31), Three = Key(usage: 32), Four = Key(usage: 33), Five = Key(usage: 34), Six = Key(usage: 35), Seven = Key(usage: 36)
    public static let Eight = Key(usage: 37), Nine = Key(usage: 38), Plus = Key(android: 81), Minus = Key(usage: 45), Multiply = Key(android: 17), Equals = Key(usage: 46)
    public static let Pound = Key(android: 18), A = Key(usage: 4), B = Key(usage: 5), C = Key(usage: 6), D = Key(usage: 7), E = Key(usage: 8), F = Key(usage: 9), G = Key(usage: 10), H = Key(usage: 11)
    public static let I = Key(usage: 12), J = Key(usage: 13), K = Key(usage: 14), L = Key(usage: 15), M = Key(usage: 16), N = Key(usage: 17), O = Key(usage: 18), P = Key(usage: 19), Q = Key(usage: 20)
    public static let R = Key(usage: 21), S = Key(usage: 22), T = Key(usage: 23), U = Key(usage: 24), V = Key(usage: 25), W = Key(usage: 26), X = Key(usage: 27), Y = Key(usage: 28), Z = Key(usage: 29)
    public static let Comma = Key(usage: 54), Period = Key(usage: 55), AltLeft = Key(usage: 226), AltRight = Key(usage: 230), ShiftLeft = Key(usage: 225), ShiftRight = Key(usage: 229)
    public static let Tab = Key(usage: 43), Spacebar = Key(usage: 44), Symbol = Key(android: 63), Browser = Key(android: 64), Envelope = Key(android: 65)
    public static let Enter = Key(usage: 40), Backspace = Key(usage: 42), Delete = Key(usage: 76), Escape = Key(usage: 41), CtrlLeft = Key(usage: 224), CtrlRight = Key(usage: 228)
    public static let CapsLock = Key(usage: 57), ScrollLock = Key(usage: 71), MetaLeft = Key(usage: 227), MetaRight = Key(usage: 231), Function = Key(android: 119)
    public static let PrintScreen = Key(usage: 70), Break = Key(usage: 72), MoveHome = Key(usage: 74), MoveEnd = Key(usage: 77), Insert = Key(usage: 73), Cut = Key(usage: 123)
    public static let Copy = Key(usage: 124), Paste = Key(usage: 125), Grave = Key(usage: 53), LeftBracket = Key(usage: 47), RightBracket = Key(usage: 48), Slash = Key(usage: 56)
    public static let Backslash = Key(usage: 49), Semicolon = Key(usage: 51), Apostrophe = Key(usage: 52), At = Key(android: 77), Number = Key(android: 78)
    public static let HeadsetHook = Key(android: 79), Focus = Key(android: 80), Menu = Key(usage: 101), Notification = Key(android: 83)
    public static let Search = Key(android: 84), PageUp = Key(usage: 75), PageDown = Key(usage: 78), PictureSymbols = Key(android: 94)
    public static let SwitchCharset = Key(android: 95), ButtonA = Key(android: 96), ButtonB = Key(android: 97), ButtonC = Key(android: 98)
    public static let ButtonX = Key(android: 99), ButtonY = Key(android: 100), ButtonZ = Key(android: 101), ButtonL1 = Key(android: 102)
    public static let ButtonR1 = Key(android: 103), ButtonL2 = Key(android: 104), ButtonR2 = Key(android: 105), ButtonThumbLeft = Key(android: 106)
    public static let ButtonThumbRight = Key(android: 107), ButtonStart = Key(android: 108), ButtonSelect = Key(android: 109)
    public static let ButtonMode = Key(android: 110), Button1 = Key(android: 188), Button2 = Key(android: 189), Button3 = Key(android: 190)
    public static let Button4 = Key(android: 191), Button5 = Key(android: 192), Button6 = Key(android: 193), Button7 = Key(android: 194)
    public static let Button8 = Key(android: 195), Button9 = Key(android: 196), Button10 = Key(android: 197), Button11 = Key(android: 198)
    public static let Button12 = Key(android: 199), Button13 = Key(android: 200), Button14 = Key(android: 201), Button15 = Key(android: 202)
    public static let Button16 = Key(android: 203), Forward = Key(android: 125), F1 = Key(usage: 58), F2 = Key(usage: 59), F3 = Key(usage: 60), F4 = Key(usage: 61), F5 = Key(usage: 62)
    public static let F6 = Key(usage: 63), F7 = Key(usage: 64), F8 = Key(usage: 65), F9 = Key(usage: 66), F10 = Key(usage: 67), F11 = Key(usage: 68), F12 = Key(usage: 69), NumLock = Key(usage: 83)
    public static let NumPad0 = Key(usage: 98), NumPad1 = Key(usage: 89), NumPad2 = Key(usage: 90), NumPad3 = Key(usage: 91), NumPad4 = Key(usage: 92), NumPad5 = Key(usage: 93)
    public static let NumPad6 = Key(usage: 94), NumPad7 = Key(usage: 95), NumPad8 = Key(usage: 96), NumPad9 = Key(usage: 97), NumPadDivide = Key(usage: 84), NumPadMultiply = Key(usage: 85)
    public static let NumPadSubtract = Key(usage: 86), NumPadAdd = Key(usage: 87), NumPadDot = Key(usage: 99), NumPadComma = Key(usage: 133), NumPadEnter = Key(usage: 88)
    public static let NumPadEquals = Key(usage: 103), NumPadLeftParenthesis = Key(android: 162), NumPadRightParenthesis = Key(android: 163)
    public static let MediaPlay = Key(android: 126), MediaPause = Key(android: 127), MediaPlayPause = Key(android: 85), MediaStop = Key(android: 86)
    public static let MediaRecord = Key(android: 130), MediaNext = Key(android: 87), MediaPrevious = Key(android: 88), MediaRewind = Key(android: 89)
    public static let MediaFastForward = Key(android: 90), MediaClose = Key(android: 128), MediaAudioTrack = Key(android: 222)
    public static let MediaEject = Key(android: 129), MediaTopMenu = Key(android: 226), MediaSkipForward = Key(android: 272)
    public static let MediaSkipBackward = Key(android: 273), MediaStepForward = Key(android: 274), MediaStepBackward = Key(android: 275)
    public static let MicrophoneMute = Key(android: 91), VolumeMute = Key(usage: 127), Info = Key(android: 165), ChannelUp = Key(android: 166)
    public static let ChannelDown = Key(android: 167), ZoomIn = Key(android: 168), ZoomOut = Key(android: 169), Tv = Key(android: 170)
    public static let Window = Key(android: 171), Guide = Key(android: 172), Dvr = Key(android: 173), Bookmark = Key(android: 174)
    public static let Captions = Key(android: 175), Settings = Key(android: 176), TvPower = Key(android: 177), TvInput = Key(android: 178)
    public static let SetTopBoxPower = Key(android: 179), SetTopBoxInput = Key(android: 180), AvReceiverPower = Key(android: 181)
    public static let AvReceiverInput = Key(android: 182), ProgramRed = Key(android: 183), ProgramGreen = Key(android: 184)
    public static let ProgramYellow = Key(android: 185), ProgramBlue = Key(android: 186), AppSwitch = Key(android: 187)
    public static let LanguageSwitch = Key(android: 204), MannerMode = Key(android: 205), Toggle2D3D = Key(android: 206)
    public static let Contacts = Key(android: 207), Calendar = Key(android: 208), Music = Key(android: 209), Calculator = Key(android: 210)
    public static let ZenkakuHankaru = Key(android: 211), Eisu = Key(android: 212), Muhenkan = Key(android: 213), Henkan = Key(android: 214)
    public static let KatakanaHiragana = Key(android: 215), Yen = Key(android: 216), Ro = Key(android: 217), Kana = Key(android: 218)
    public static let Assist = Key(android: 219), BrightnessDown = Key(android: 220), BrightnessUp = Key(android: 221), Sleep = Key(android: 223)
    public static let WakeUp = Key(android: 224), SoftSleep = Key(android: 276), Pairing = Key(android: 225), LastChannel = Key(android: 229)
    public static let TvDataService = Key(android: 230), VoiceAssist = Key(android: 231), TvRadioService = Key(android: 232)
    public static let TvTeletext = Key(android: 233), TvNumberEntry = Key(android: 234), TvTerrestrialAnalog = Key(android: 235)
    public static let TvTerrestrialDigital = Key(android: 236), TvSatellite = Key(android: 237), TvSatelliteBs = Key(android: 238)
    public static let TvSatelliteCs = Key(android: 239), TvSatelliteService = Key(android: 240), TvNetwork = Key(android: 241)
    public static let TvAntennaCable = Key(android: 242), TvInputHdmi1 = Key(android: 243), TvInputHdmi2 = Key(android: 244)
    public static let TvInputHdmi3 = Key(android: 245), TvInputHdmi4 = Key(android: 246), TvInputComposite1 = Key(android: 247)
    public static let TvInputComposite2 = Key(android: 248), TvInputComponent1 = Key(android: 249), TvInputComponent2 = Key(android: 250)
    public static let TvInputVga1 = Key(android: 251), TvAudioDescription = Key(android: 252), TvAudioDescriptionMixingVolumeUp = Key(android: 253)
    public static let TvAudioDescriptionMixingVolumeDown = Key(android: 254), TvZoomMode = Key(android: 255), TvContentsMenu = Key(android: 256)
    public static let TvMediaContextMenu = Key(android: 257), TvTimerProgramming = Key(android: 258), StemPrimary = Key(android: 264)
    public static let Stem1 = Key(android: 265), Stem2 = Key(android: 266), Stem3 = Key(android: 267), AllApps = Key(android: 284)
    public static let Refresh = Key(android: 285), ThumbsUp = Key(android: 286), ThumbsDown = Key(android: 287), ProfileSwitch = Key(android: 288)
    public static let NumPadDirectionUp = Key(usage: -1000000001), NumPadDirectionDown = Key(usage: -1000000002), NumPadDirectionLeft = Key(usage: -1000000003)
    public static let NumPadDirectionRight = Key(usage: -1000000004), NumPadMoveHome = Key(usage: -1000000005), NumPadMoveEnd = Key(usage: -1000000006)
    public static let NumPadPageUp = Key(usage: -1000000007), NumPadPageDown = Key(usage: -1000000008), NumPadInsert = Key(usage: -1000000009)
    public static let NumPadDelete = Key(usage: -1000000010)

    #if os(Android) || os(Linux)
    /// Compose's `Key.nativeKeyCode`: android.view.KeyEvent's KEYCODE_ number.
    public var nativeKeyCode: Int {
        if keyCode < 0 { return keyCode }     // the number pad's arrows without Num Lock are Compose's own
        if keyCode >= 0x10000 { return keyCode - 0x10000 }
        return Int(Self.hidOfAndroid.first { $0.value == keyCode }?.key ?? 0)
    }
    #endif

    /// Android's key code as a Key.
    static func android(_ code: Int32) -> Key { hidOfAndroid[code].map { Key(usage: $0) } ?? Key(android: Int(code)) }
    private static let hidOfAndroid: [Int32: Int] = [
        259: 117, 19: 82, 20: 81, 21: 80, 22: 79, 24: 128, 25: 129, 7: 39, 8: 30, 9: 31, 10: 32, 11: 33, 12: 34, 13: 35, 14: 36, 15: 37,
        16: 38, 69: 45, 70: 46, 29: 4, 30: 5, 31: 6, 32: 7, 33: 8, 34: 9, 35: 10, 36: 11, 37: 12, 38: 13, 39: 14, 40: 15, 41: 16,
        42: 17, 43: 18, 44: 19, 45: 20, 46: 21, 47: 22, 48: 23, 49: 24, 50: 25, 51: 26, 52: 27, 53: 28, 54: 29, 55: 54, 56: 55, 57: 226,
        58: 230, 59: 225, 60: 229, 61: 43, 62: 44, 66: 40, 67: 42, 112: 76, 111: 41, 113: 224, 114: 228, 115: 57, 116: 71, 117: 227,
        118: 231, 120: 70, 121: 72, 122: 74, 123: 77, 124: 73, 277: 123, 278: 124, 279: 125, 68: 53, 71: 47, 72: 48, 76: 56, 73: 49,
        74: 51, 75: 52, 82: 101, 92: 75, 93: 78, 131: 58, 132: 59, 133: 60, 134: 61, 135: 62, 136: 63, 137: 64, 138: 65, 139: 66,
        140: 67, 141: 68, 142: 69, 143: 83, 144: 98, 145: 89, 146: 90, 147: 91, 148: 92, 149: 93, 150: 94, 151: 95, 152: 96, 153: 97,
        154: 84, 155: 85, 156: 86, 157: 87, 158: 99, 159: 133, 160: 88, 161: 103, 164: 127
    ]
}
#endif
