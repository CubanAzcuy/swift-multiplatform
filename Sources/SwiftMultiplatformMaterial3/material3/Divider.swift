/*
 * Copyright 2022 The Android Open Source Project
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
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
import SwiftMultiplatform

/// A thin line across a list or a page.
public func HorizontalDivider(_ modifier: Modifier = .empty, thickness: CGFloat = DividerDefaults.Thickness, color: Color? = nil,
                              file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [modifier, thickness, color as Any]) {
        let c = color ?? DividerDefaults.color
        Canvas(modifier.fillMaxWidth().height(thickness), file: file, line: line, column: column) {
            $0.drawLine(c, start: CGPoint(x: 0, y: thickness / 2), end: CGPoint(x: $0.size.width, y: thickness / 2), strokeWidth: thickness)
        }
    }
}
/// A thin line between things side by side.
public func VerticalDivider(_ modifier: Modifier = .empty, thickness: CGFloat = DividerDefaults.Thickness, color: Color? = nil,
                            file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [modifier, thickness, color as Any]) {
        let c = color ?? DividerDefaults.color
        Canvas(modifier.fillMaxHeight().width(thickness), file: file, line: line, column: column) {
            $0.drawLine(c, start: CGPoint(x: thickness / 2, y: 0), end: CGPoint(x: thickness / 2, y: $0.size.height), strokeWidth: thickness)
        }
    }
}
public enum DividerDefaults {
    public static let Thickness = DividerTokens.thickness
    public static var color: Color { DividerTokens.color(LocalMaterialColorScheme.current) }
}

/// Renamed to HorizontalDivider.
@available(*, deprecated, renamed: "HorizontalDivider")
public func Divider(_ modifier: Modifier = .empty, thickness: CGFloat = DividerDefaults.Thickness, color: Color? = nil,
                    file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [modifier, thickness, color as Any]) {
        Box(modifier.fillMaxWidth().height(thickness == 0 ? 1 / PixelGrid.scale : thickness).background(color ?? DividerDefaults.color),
            file: file, line: line, column: column)
    }
}
#endif
