/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
// Modified for SwiftMultiplatform: translated to Swift; the values go through a property list, as they do when the app saves them.
#if canImport(UIKit)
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
        let saved = registry.performSavePropertyList()
        shouldEmitChildren.value = false
        try composeTest.waitForIdle()
        registry = SaveableStateRegistry(propertyList: saved)
        shouldEmitChildren.value = true
        try composeTest.waitForIdle()
    }
}
#endif
