/*
 * Copyright 2019 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
// Modified for SwiftMultiplatform: translated from Kotlin.
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Android's own semantics (SemanticsProperties.android.kt).
public enum SemanticsPropertiesAndroid {
    /// Test tags below this node become Android resource ids.
    public static let TestTagsAsResourceId = SemanticsPropertyKey<Bool>(name: "TestTagsAsResourceId", important: false, mergePolicy: { p, _ in p })
    public static let AccessibilityClassName = SemanticsPropertyKey<String>(name: "AccessibilityClassName", important: true, mergePolicy: { p, _ in p })
}

public extension SemanticsConfiguration {
    var testTagsAsResourceId: Bool? {
        get { getOrNull(SemanticsPropertiesAndroid.TestTagsAsResourceId) }
        set { update(SemanticsPropertiesAndroid.TestTagsAsResourceId, newValue) }
    }
    var accessibilityClassName: String? {
        get { getOrNull(SemanticsPropertiesAndroid.AccessibilityClassName) }
        set { update(SemanticsPropertiesAndroid.AccessibilityClassName, newValue) }
    }
    var fillableData: FillableData? {
        get { getOrNull(SemanticsProperties.FillableData) }
        set { update(SemanticsProperties.FillableData, newValue) }
    }
}
#endif
