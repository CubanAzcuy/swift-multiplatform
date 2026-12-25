/*
 * Copyright 2022 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift: one type on every platform, read only on Android; EmojiSupportMatch from EmojiSupportMatch.android.kt.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Compose's PlatformTextStyle. Android reads it; Apple's text has no font padding and ignores it.
public struct PlatformTextStyle: Hashable {
    public var paragraphStyle: PlatformParagraphStyle?
    public init(paragraphStyle: PlatformParagraphStyle? = nil) { self.paragraphStyle = paragraphStyle }
    public init(includeFontPadding: Bool) { paragraphStyle = PlatformParagraphStyle(includeFontPadding: includeFontPadding) }
    public init(emojiSupportMatch: EmojiSupportMatch) { paragraphStyle = PlatformParagraphStyle(emojiSupportMatch: emojiSupportMatch) }
}

/// Compose's PlatformParagraphStyle.
public struct PlatformParagraphStyle: Hashable {
    /// Room above the first line and under the last for the tallest letters of the font, as Android's TextView has.
    public var includeFontPadding: Bool
    /// Android: which emoji EmojiCompat draws, where the app has it.
    public var emojiSupportMatch = EmojiSupportMatch.Default
    public init(includeFontPadding: Bool = false) { self.includeFontPadding = includeFontPadding }
    public init(emojiSupportMatch: EmojiSupportMatch) { includeFontPadding = false; self.emojiSupportMatch = emojiSupportMatch }
}

/// Compose's EmojiSupportMatch: with EmojiCompat, which emoji it draws.
public struct EmojiSupportMatch: Hashable, CustomStringConvertible, Sendable {
    let value: Int
    /// The ones the phone's font can't.
    public static let Default = EmojiSupportMatch(value: 0)
    /// None: the text is drawn as the phone draws it.
    public static let None = EmojiSupportMatch(value: 1)
    /// Every one.
    public static let All = EmojiSupportMatch(value: 2)
    public var description: String { "EmojiSupportMatch." + ["Default", "None", "All"][value] }
}
#endif
