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
// Modified for SwiftMultiplatform: translated to Swift. Not here yet: the focus ring and the ripple theme configuration.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

/// Material's ripple for `clickable` and `indication`. `bounded`: it stays inside the component; otherwise it is a circle around its
/// middle. Without a colour it takes the content colour of the place.
public func ripple(bounded: Bool = true, radius: CGFloat? = nil, color: Color? = nil) -> any Indication { RippleIndication(bounded: bounded, radius: radius, color: color) }

struct RippleIndication: Indication, Hashable {
    var bounded: Bool, radius: CGFloat?, color: Color?
    /// Drawing can't read composition locals, so the colour is looked up while composing.
    func resolved() -> RippleIndication { color != nil ? self : RippleIndication(bounded: bounded, radius: radius, color: LocalContentColor.current) }
    func create(_ source: InteractionSource) -> IndicationNode {
        RippleNode(source: source, bounded: bounded, radius: radius, color: color ?? .black,
                   alpha: RippleAlpha(draggedAlpha: StateTokens.draggedStateLayerOpacity, focusedAlpha: StateTokens.focusStateLayerOpacity,
                                      hoveredAlpha: StateTokens.hoverStateLayerOpacity, pressedAlpha: StateTokens.pressedStateLayerOpacity))
    }
    var indicationKey: AnyHashable { AnyHashable(self) }
}
#endif
