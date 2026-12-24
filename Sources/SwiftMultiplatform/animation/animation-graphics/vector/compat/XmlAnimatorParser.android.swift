/*
 * Copyright 2021 The Android Open Source Project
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
// Modified for SwiftMultiplatform: Kotlin reads the XML (its XmlAnimatorParser.android.kt); this makes the animators from its lines.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

/// The `target` lines that follow those of an animated vector, each with its animator.
func parseTargets(_ lines: [[String]]) -> [AnimatedVectorTarget] {
    guard var i = lines.firstIndex(where: { $0[0] == "target" }) else { return [] }
    var out: [AnimatedVectorTarget] = []
    func animator() -> Animator? {
        guard i < lines.count else { return nil }
        let l = lines[i]
        i += 1
        if l[0] == "set" {
            var all: [Animator] = []
            while i < lines.count, lines[i][0] != "endset", let a = animator() { all.append(a) }
            i += 1
            return .animatorSet(all, ordering: l[1] == "0" ? .together : .sequentially)
        }
        guard l[0] == "animator" else { return nil }
        var holders: [PropertyValuesHolder] = []
        while i < lines.count, lines[i][0] == "holder" {
            let h = lines[i]
            i += 1
            var keys: [(CGFloat, Easing, String)] = []
            while i < lines.count, lines[i][0] == "key" { let k = lines[i]; keys.append((CGFloat(Float(k[1]) ?? 0), parseInterpolator(k[2]), k[3])); i += 1 }
            switch h[2] {
            case "0": holders.append(PropertyValuesHolder(h[1], keys.map { VectorKeyframe(CGFloat($0.0), CGFloat(Float($0.2) ?? 0), $0.1) }))
            case "2": holders.append(PropertyValuesHolder(h[1], keys.map { VectorKeyframe($0.0, addPathNodes($0.2), $0.1) }))
            case "3": holders.append(PropertyValuesHolder(h[1], keys.map { VectorKeyframe($0.0, androidColor(Int32($0.2) ?? 0), $0.1) }))
            default: break     // whole numbers: no property of a vector has them
            }
        }
        return .objectAnimator(duration: Int(l[1]) ?? 300, startDelay: Int(l[2]) ?? 0, repeatCount: Int(l[3]) ?? 0, repeatMode: l[4] == "2" ? .reverse : .restart, holders)
    }
    while i < lines.count {
        guard lines[i][0] == "target", lines[i].count > 1 else { i += 1; continue }
        let name = lines[i][1]
        i += 1
        if let a = animator() { out.append(AnimatedVectorTarget(name, a)) }
    }
    return out
}

private func parseInterpolator(_ s: String) -> Easing {
    let name = s.prefix { $0 != " " }, rest = s.dropFirst(name.count + 1), n = name == "path" ? [] : rest.split(separator: " ").map { Float($0) ?? 0 }
    switch name {
    case "linear": return LinearEasing
    case "cubic": return Easing(n[0], n[1], n[2], n[3])
    case "accelerate": return n[0] == 1 ? AccelerateEasing : accelerateEasing(n[0])
    case "decelerate": return n[0] == 1 ? DecelerateEasing : decelerateEasing(n[0])
    case "cycle": return cycleEasing(n[0])
    case "anticipate": return anticipateEasing(n[0])
    case "overshoot": return overshootEasing(n[0])
    case "anticipateOvershoot": return anticipateOvershootEasing(n[0], n[1])
    case "bounce": return BounceEasing
    case "path": return PathEasing(addPathNodes(String(rest)).toPath())
    default: return AccelerateDecelerateEasing
    }
}
#endif
