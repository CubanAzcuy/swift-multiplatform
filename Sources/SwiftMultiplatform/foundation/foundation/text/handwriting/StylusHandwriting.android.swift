/*
 * Copyright 2024 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift. A pointerInput instead of a node; no deep press.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

extension Modifier {
    /// A pen that moves past the handwriting slop calls `onHandwritingSlopExceeded` and keeps the rest of the gesture.
    /// Writing started near the element counts too (HandwritingBoundsExpansion). The slop is 0 where Android has no
    /// handwriting (before 14).
    __consuming func stylusHandwriting(_ key: AnyHashable, showHoverIcon: Bool = true, focused: @escaping @MainActor () -> Bool = { false },
                           slop: @escaping @MainActor () -> CGFloat,
                           _ onHandwritingSlopExceeded: @escaping @MainActor () -> Void) -> Modifier {
        // TextPointerIcon.android.kt's handwritingPointerIcon (PointerIcon.TYPE_HANDWRITING), where there is handwriting.
        var supported = false
        assumeMainActor { supported = (ComposeView.current?.handwritingSlop ?? 0) > 0 }
        let hover = showHoverIcon && supported
            ? stylusHoverIcon(.type(1022), touchBoundsExpansion: TouchBoundsExpansion(start: 10, top: 40, end: 10, bottom: 40)) : self
        return hover.pointerInput(stylusExpansion: TouchBoundsExpansion(start: 10, top: 40, end: 10, bottom: 40), key) { scope in
            try await scope.awaitEachGesture { s in
                let down = try await s.awaitFirstDown(requireUnconsumed: true, pass: .initial)
                guard down.type == .stylus || down.type == .eraser else { return }
                var most: CGFloat = 0, has = false
                assumeMainActor { most = slop(); has = focused() }
                guard most > 0 else { return }
                let inside = down.position.x >= 0 && down.position.x < s.size.width && down.position.y >= 0 && down.position.y < s.size.height
                let pass: PointerEventPass = has || inside ? .initial : .main
                while true {
                    let e = try await s.awaitPointerEvent(pass)
                    guard let ch = e.changes.first(where: { !$0.isConsumed && $0.id == down.id && $0.pressed }),
                          ch.uptimeMillis - down.uptimeMillis < s.viewConfiguration.longPressTimeoutMillis, !e.isDeepPress else { return }
                    if hypot(ch.position.x - down.position.x, ch.position.y - down.position.y) > most { ch.consume(); break }
                }
                assumeMainActor { onHandwritingSlopExceeded() }
                while true {
                    let e = try await s.awaitPointerEvent(.initial)
                    guard let ch = e.changes.first(where: { !$0.isConsumed && $0.id == down.id && $0.pressed }) else { return }
                    ch.consume()
                }
            }
        }
    }
}
#endif
