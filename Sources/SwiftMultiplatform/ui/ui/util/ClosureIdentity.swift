/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
import SwiftMultiplatformRuntime

/// Closures compared as Kotlin compares lambdas: by identity. `T` is a struct with nothing in it but closures of written-out types.
///
/// A closure is the address of its code and a pointer to what it captured. The old one is kept here, so nothing else can get its
/// address: two equal pairs are the same closure. A closure that captures nothing, or one object only, is equal each time its line
/// runs; any other is a new one each time, and counts as changed. (Not for a generic function type: Swift wraps those.)
package struct SameClosures<T>: Equatable {
    let closures: T
    package init(_ closures: T) { self.closures = closures }
    package static func == (a: SameClosures, b: SameClosures) -> Bool {
        withUnsafeBytes(of: a.closures) { x in withUnsafeBytes(of: b.closures) { y in x.elementsEqual(y) } }
    }
}

/// Anything, by the runtime's rules for parameters.
package struct SameValue: Equatable {
    let value: Any?
    package init(_ value: Any?) { self.value = value }
    package static func == (a: SameValue, b: SameValue) -> Bool { a.value == nil && b.value == nil || a.value != nil && b.value != nil && areEqual(a.value!, b.value!) }
}
