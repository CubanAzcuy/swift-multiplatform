/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
// Modified for SwiftMultiplatform: translated to Swift; the registry is part of ComposeUiTest.
#if canImport(UIKit) || os(Android) || os(Linux)
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
import SwiftMultiplatformRuntime

/// Work the test can't see (a network or database load) that `waitForIdle` has to wait for.
public protocol IdlingResource: AnyObject {
    var isIdleNow: Bool { get }
    func getDiagnosticMessageIfBusy() -> String?
}
public extension IdlingResource { func getDiagnosticMessageIfBusy() -> String? { nil } }
#endif
