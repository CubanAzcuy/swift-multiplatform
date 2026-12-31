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
// Modified for SwiftMultiplatform: androidx.compose.material3.windowsizeclass 1.5.0 in Swift. Its WindowSizeClass is Material3WindowSizeClass here, since
// window-core's has that name in this module, and calculateWindowSizeClass needs no Activity: the window's size comes from LocalWindowInfo.
#if canImport(UIKit) || os(Android) || os(Linux)
import SwiftMultiplatform
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
import SwiftMultiplatformRuntime

public struct Material3WindowSizeClass: Hashable, CustomStringConvertible {
    public let widthSizeClass: WindowWidthSizeClass
    public let heightSizeClass: WindowHeightSizeClass

    public static func calculateFromSize(_ width: Dp, _ height: Dp,
                                         supportedWidthSizeClasses: Set<WindowWidthSizeClass> = WindowWidthSizeClass.DefaultSizeClasses,
                                         supportedHeightSizeClasses: Set<WindowHeightSizeClass> = WindowHeightSizeClass.DefaultSizeClasses) -> Material3WindowSizeClass {
        Material3WindowSizeClass(widthSizeClass: .fromWidth(width, supportedWidthSizeClasses), heightSizeClass: .fromHeight(height, supportedHeightSizeClasses))
    }

    /// Compose's `calculateFromSize(size: DpSize, ...)`.
    public static func calculateFromSize(_ size: DpSize, supportedWidthSizeClasses: Set<WindowWidthSizeClass> = WindowWidthSizeClass.DefaultSizeClasses,
                                         supportedHeightSizeClasses: Set<WindowHeightSizeClass> = WindowHeightSizeClass.DefaultSizeClasses) -> Material3WindowSizeClass {
        calculateFromSize(size.width, size.height, supportedWidthSizeClasses: supportedWidthSizeClasses, supportedHeightSizeClasses: supportedHeightSizeClasses)
    }

    public var description: String { "WindowSizeClass(\(widthSizeClass), \(heightSizeClass))" }
}

public struct WindowWidthSizeClass: Hashable, Comparable, CustomStringConvertible {
    private let value: Int
    public static let Compact = WindowWidthSizeClass(value: 0), Medium = WindowWidthSizeClass(value: 1), Expanded = WindowWidthSizeClass(value: 2)
    public static let DefaultSizeClasses: Set<WindowWidthSizeClass> = [Compact, Medium, Expanded]
    private static let allSizeClassList = [Expanded, Medium, Compact]
    public static let AllSizeClasses = Set(allSizeClassList)

    private var breakpoint: Dp { self == .Expanded ? 840 : self == .Medium ? 600 : 0 }
    public static func < (a: WindowWidthSizeClass, b: WindowWidthSizeClass) -> Bool { a.breakpoint < b.breakpoint }
    public var description: String { "WindowWidthSizeClass." + (self == .Compact ? "Compact" : self == .Medium ? "Medium" : "Expanded") }

    static func fromWidth(_ width: Dp, _ supported: Set<WindowWidthSizeClass>) -> WindowWidthSizeClass {
        precondition(width >= 0, "Width must not be negative")
        precondition(!supported.isEmpty, "Must support at least one size class")
        var smallestSupported = Compact
        for c in allSizeClassList where supported.contains(c) {
            if width >= c.breakpoint { return c }
            smallestSupported = c
        }
        return smallestSupported
    }
}

public struct WindowHeightSizeClass: Hashable, Comparable, CustomStringConvertible {
    private let value: Int
    public static let Compact = WindowHeightSizeClass(value: 0), Medium = WindowHeightSizeClass(value: 1), Expanded = WindowHeightSizeClass(value: 2)
    public static let DefaultSizeClasses: Set<WindowHeightSizeClass> = [Compact, Medium, Expanded]
    private static let allSizeClassList = [Expanded, Medium, Compact]
    public static let AllSizeClasses = Set(allSizeClassList)

    private var breakpoint: Dp { self == .Expanded ? 900 : self == .Medium ? 480 : 0 }
    public static func < (a: WindowHeightSizeClass, b: WindowHeightSizeClass) -> Bool { a.breakpoint < b.breakpoint }
    public var description: String { "WindowHeightSizeClass." + (self == .Compact ? "Compact" : self == .Medium ? "Medium" : "Expanded") }

    static func fromHeight(_ height: Dp, _ supported: Set<WindowHeightSizeClass>) -> WindowHeightSizeClass {
        precondition(height >= 0, "Width must not be negative")
        precondition(!supported.isEmpty, "Must support at least one size class")
        var smallestSupported = Expanded
        for c in allSizeClassList where supported.contains(c) {
            if height >= c.breakpoint { return c }
            smallestSupported = c
        }
        return smallestSupported
    }
}

/// The window's size classes; readers recompose when the window changes.
public func calculateWindowSizeClass() -> Material3WindowSizeClass {
    let size = LocalWindowInfo.current.containerSize
    return .calculateFromSize(size.width, size.height)
}
#endif
