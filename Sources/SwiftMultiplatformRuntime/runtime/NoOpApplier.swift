/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */

/// Applier for a composition with no node tree at all (presenters without a screen, tests).
public final class NoOpApplier: Applier {
    public init() {}

    public func insert(parent: AnyObject, index: Int, node: AnyObject) {}
    public func remove(parent: AnyObject, index: Int, count: Int) {}
    public func move(parent: AnyObject, from: Int, to: Int, count: Int) {}
    public func clear() {}
}
