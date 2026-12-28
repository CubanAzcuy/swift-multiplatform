/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
// Modified for SwiftMultiplatform: translated to Swift; the values go through a property list, as they do when the app saves them.
#if canImport(UIKit) || os(Android) || os(Linux)
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#else
import Foundation
#endif
import SwiftMultiplatformRuntime

/// Tests that `rememberSaveable` state comes back after the content is saved, taken down and made again.
///
/// ```swift
/// let tester = StateRestorationTester(t)
/// try tester.setContent { Counter() }
/// try t.onNodeWithText("Increment").performClick()
/// try tester.emulateSaveAndRestore()
/// ```
public final class StateRestorationTester {
    private let composeTest: ComposeUiTest
    private var registry = SaveableStateRegistry()
    private let shouldEmitChildren = mutableStateOf(true)
    private var isSet = false

    public init(_ composeTest: ComposeUiTest) { self.composeTest = composeTest }

    public func setContent(_ content: @escaping () -> Void) throws {
        try composeTest.setContent { [self] in
            CompositionLocalProvider(LocalSaveableStateRegistry.provides(registry)) {
                if shouldEmitChildren.value { content() }
            }
        }
        isSet = true
    }

    public func emulateSaveAndRestore() throws {
        precondition(isSet, "setContent should be called first!")
        try composeTest.waitForIdle()
        let saved = try roundTrip(registry.performSavePropertyList())
        shouldEmitChildren.value = false
        try composeTest.waitForIdle()
        registry = SaveableStateRegistry(propertyList: saved)
        shouldEmitChildren.value = true
        try composeTest.waitForIdle()
    }

    /// Through bytes and back, as state goes to the system and returns; Compose's limit for what may be saved is 1 MB.
    private func roundTrip(_ saved: [String: Any]) throws -> [String: Any] {
        #if os(Android) || os(Linux)
        let bytes = SavedState.encode(saved)
        #else
        let bytes = try PropertyListSerialization.data(fromPropertyList: saved, format: .binary, options: 0)
        #endif
        guard bytes.count <= 1024 * 1024 else {
            throw ComposeTestAssertionError("Saved state exceeds maximum size (1 MB): \(bytes.count) bytes.")
        }
        #if os(Android) || os(Linux)
        return SavedState.decode(bytes)
        #else
        return try PropertyListSerialization.propertyList(from: bytes, format: nil) as? [String: Any] ?? [:]
        #endif
    }
}
#endif
