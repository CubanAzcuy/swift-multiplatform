/*
 * Copyright 2026 The Android Open Source Project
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

/// Darkens what is behind a drawer or a sheet. `alpha` is read while drawing, so a moving drawer recomposes nothing.
public func Scrim(contentDescription: String?, modifier: Modifier = .empty, onClick: (() -> Void)? = {},
                  alpha: @escaping () -> Float = { 1 }, color: Color? = nil,
                  file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [contentDescription as Any, modifier, SameClosure(f: onClick), SameFunction(alpha), color as Any]) {
        let color = color ?? ScrimDefaults.color
        // No colour, no scrim: nothing drawn and nothing to tap.
        guard color.isSpecified else { return }
        var dismiss = Modifier.empty
        let click = rememberUpdatedState(onClick, file: file, line: line, column: column)
        if let onClick {
            dismiss = dismiss.pointerInput("scrim") { scope in try await scope.detectTapGestures(onTap: { _ in click.value?() }) }
                .semantics(mergeDescendants: true) { s in
                    s.traversalIndex = 1
                    s.contentDescription = contentDescription
                    s.onClick { click.value?(); return true }
                }
        }
        Canvas(modifier.fillMaxSize().then(dismiss), file: file, line: line, column: column) { d in
            let a = min(max(alpha(), 0), 1)
            if a > 0 { d.drawRect(color.copy(alpha: color.a * a)) }
        }
    }
}

public enum ScrimDefaults {
    public static var color: Color { ScrimTokens.containerColor(LocalMaterialColorScheme.current).copy(alpha: ScrimTokens.containerOpacity) }
}
#endif
