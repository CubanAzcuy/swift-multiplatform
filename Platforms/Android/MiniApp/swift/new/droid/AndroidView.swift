/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
import Shim
import Shim
import MetalComposeRuntime

/// A native view Kotlin registered under `id`, drawn at this place in the order.
public func AndroidView(id: Int32, modifier: Modifier = .empty, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    Box(modifier
        .drawBehind { s in s.recorder.addNativeView(id, CGRect(origin: s.origin, size: s.size)) }
        .onGloballyPositioned { c in DroidHost.current?.viewRects[id] = c.boundsInRoot }, file: file, line: line, column: column)
}
