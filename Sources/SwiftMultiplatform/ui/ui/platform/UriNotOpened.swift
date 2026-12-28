/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
/// What `UriHandler.openUri` throws for a link that is invalid or that nothing opens.
public struct UriNotOpened: Error, CustomStringConvertible {
    public let uri: String
    public init(uri: String) { self.uri = uri }
    public var description: String { "Can't open \(uri)." }
}
