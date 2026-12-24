/*
 * Copyright 2023 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// How large a pager's pages are along its axis.
public struct PageSize: Equatable {
    enum Kind: Equatable { case fill, fixed(CGFloat), calculated(Lambda<(CGFloat, CGFloat) -> CGFloat>) }
    let kind: Kind
    /// Each page fills the viewport (minus contentPadding).
    public static let fill = PageSize(kind: .fill), Fill = fill
    /// Each page has this size.
    public static func fixed(_ size: CGFloat) -> PageSize { PageSize(kind: .fixed(size)) }
    public static func Fixed(_ size: CGFloat) -> PageSize { fixed(size) }
    private init(kind: Kind) { self.kind = kind }
    /// A page size of your own, three pages at a time for example: `PageSize { available, spacing in (available - 2 * spacing) / 3 }`.
    public init(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                calculateMainAxisPageSize: @escaping (_ availableSpace: CGFloat, _ pageSpacing: CGFloat) -> CGFloat) {
        kind = .calculated(memoLambda(file, line, column, calculateMainAxisPageSize))
    }
    func calculateMainAxisPageSize(_ availableSpace: CGFloat, _ pageSpacing: CGFloat) -> CGFloat {
        switch kind {
        case .fill: return availableSpace
        case .fixed(let size): return size
        case .calculated(let f): return f.fn(availableSpace, pageSpacing)
        }
    }
}
#endif
