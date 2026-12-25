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

#if os(Android)   // Android only
/// What autofill asks Android's Credential Manager with: an `android.credentials.GetCredentialRequest` and the
/// `android.os.OutcomeReceiver` that hears the answer, both made by the app. Android 15 and later read it.
public struct CredentialRequestData {
    public let request: JavaObject
    public let callback: JavaObject
    public init(request: JavaObject, callback: JavaObject) { self.request = request; self.callback = callback }
}
public extension SemanticsProperties {
    static let CredentialRequest = SemanticsPropertyKey<CredentialRequestData>(name: "CredentialRequest")
}
public extension SemanticsPropertyReceiver {
    var credentialRequest: CredentialRequestData? {
        get { getOrNull(SemanticsProperties.CredentialRequest) }
        set { if let newValue { set(SemanticsProperties.CredentialRequest, newValue) } }
    }
}
#endif
#endif
