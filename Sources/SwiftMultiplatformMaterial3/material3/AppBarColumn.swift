/*
 * Copyright 2025 The Android Open Source Project
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 * http://www.apache.org/licenses/LICENSE-2.0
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

public final class AppBarColumnScope: AppBarScope {}

/// Items of an app bar under each other. Those that don't fit, or are more than `maxItemCount`, go to a menu.
public func AppBarColumn(modifier: Modifier = .empty, overflowIndicator: ((AppBarMenuState) -> Void)? = nil, maxItemCount: Int = .max,
                      file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping (AppBarColumnScope) -> Void) {
    restartable(siteKey(file, line, column), [modifier, SameFunction(overflowIndicator), maxItemCount, SameFunction(content)]) {
        let scope = AppBarColumnScope()
        content(scope)
        overflowLayout(true, modifier, overflowIndicator, maxItemCount, scope.items, file, line, column)
    }
}
#endif
