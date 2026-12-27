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
// Modified for SwiftMultiplatform: translated to Swift. The beyond-bounds search is OneDimensionalFocusSearch.swift's.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

extension FocusTargetNode {
    /// nil when a custom destination cancelled the move.
    func twoDimensionalFocusSearch(_ direction: FocusDirection, _ previousRect: CGRect?, _ onFound: (FocusTargetNode) -> Bool) -> Bool? {
        let state = searchState
        if !state.isFocused && !state.hasFocus {
            if canFocus { return onFound(self) }
            guard let previousRect else { return findChildCorrespondingToFocusEnter(direction, onFound) }
            return searchChildren(previousRect, nil, direction, onFound)
        }
        if state.isFocused { return findChildCorrespondingToFocusEnter(direction, onFound) }
        guard let child = activeChild else { return false }
        let s = child.searchState
        if s.isFocused { return generateAndSearchChildren(previousRect ?? child.focusRect, previousRect == nil ? child : nil, direction, onFound) }
        let found = child.twoDimensionalFocusSearch(direction, previousRect, onFound)
        if found != false { return found }
        let active = child.activeNode ?? child
        return generateAndSearchChildren(previousRect ?? active.focusRect, previousRect == nil ? active : nil, direction, onFound)
    }

    func findChildCorrespondingToFocusEnter(_ direction: FocusDirection, _ onFound: (FocusTargetNode) -> Bool) -> Bool {
        var children: [FocusTargetNode] = []
        collectAccessibleChildren(into: &children)
        if children.count <= 1 { return children.first.map(onFound) ?? false }
        let requested: FocusDirection = direction == .enter ? .right : direction
        let r = focusRect
        let from = requested == .right || requested == .down ? CGRect(x: r.minX, y: r.minY, width: 0, height: 0) : CGRect(x: r.maxX, y: r.maxY, width: 0, height: 0)
        return Self.findBestCandidate(children, from, requested).map(onFound) ?? false
    }

    /// `active`: what has the focus, asked for its place again after each new item. Those can push it on when it is past the edge itself, and
    /// it would be taken for its own neighbour.
    private func generateAndSearchChildren(_ focused: CGRect, _ active: FocusTargetNode?, _ direction: FocusDirection, _ onFound: (FocusTargetNode) -> Bool) -> Bool {
        searchChildren(focused, active, direction, onFound)
            || searchBeyondBounds(direction) { searchChildren(active?.focusRect ?? focused, active, direction, onFound) }
    }

    private func searchChildren(_ focused: CGRect, _ active: FocusTargetNode?, _ direction: FocusDirection, _ onFound: (FocusTargetNode) -> Bool) -> Bool {
        var children = focusChildren
        while !children.isEmpty {
            guard let next = Self.findBestCandidate(children, focused, direction) else { return false }
            if next.canFocus { return onFound(next) }
            if next.generateAndSearchChildren(focused, active, direction, onFound) { return true }
            children.removeAll { $0 === next }
        }
        return false
    }

    private func collectAccessibleChildren(into out: inout [FocusTargetNode]) {
        for c in focusChildren where c.isAttached {
            if c.canFocus { out.append(c) } else { c.collectAccessibleChildren(into: &out) }
        }
    }

    #if os(tvOS)
    /// The nearest stop that way inside the groups that lie under `source`. Not in Compose: Apple TV's side menu stands over its page.
    func nearestStopBeneath(_ source: FocusTargetNode, _ direction: FocusDirection) -> FocusTargetNode? {
        var stops: [FocusTargetNode] = []
        collectStopsBeneath(source, source.focusRect, into: &stops)
        return Self.findBestCandidate(stops, source.focusRect, direction)
    }
    private func collectStopsBeneath(_ source: FocusTargetNode, _ rect: CGRect, into out: inout [FocusTargetNode]) {
        for c in focusChildren where c.isAttached && !c.canFocus {
            if c.isFocusAncestor(of: source) { c.collectStopsBeneath(source, rect, into: &out) } else if c.focusRect.intersects(rect) { c.collectAccessibleChildren(into: &out) }
        }
    }
    #endif

    private static func findBestCandidate(_ nodes: [FocusTargetNode], _ focused: CGRect, _ direction: FocusDirection) -> FocusTargetNode? {
        var best: CGRect
        switch direction {
        case .left: best = focused.offsetBy(dx: focused.width + 1, dy: 0)
        case .right: best = focused.offsetBy(dx: -(focused.width + 1), dy: 0)
        case .up: best = focused.offsetBy(dx: 0, dy: focused.height + 1)
        default: best = focused.offsetBy(dx: 0, dy: -(focused.height + 1))
        }
        var result: FocusTargetNode?
        for node in nodes {
            let r = node.focusRect
            if isBetterCandidate(r, best, focused, direction) { best = r; result = node }
        }
        return result
    }
}

/// Distances are in pixels, cut to whole numbers, as in the original.
func isBetterCandidate(_ proposed: CGRect, _ current: CGRect, _ focused: CGRect, _ direction: FocusDirection) -> Bool {
    func isCandidate(_ r: CGRect) -> Bool {
        switch direction {
        case .left: return (focused.maxX > r.maxX || focused.minX >= r.maxX) && focused.minX > r.minX
        case .right: return (focused.minX < r.minX || focused.maxX <= r.minX) && focused.maxX < r.maxX
        case .up: return (focused.maxY > r.maxY || focused.minY >= r.maxY) && focused.minY > r.minY
        default: return (focused.minY < r.minY || focused.maxY <= r.minY) && focused.maxY < r.maxY
        }
    }
    func major(_ r: CGRect) -> CGFloat {
        let d: CGFloat
        switch direction {
        case .left: d = focused.minX - r.maxX
        case .right: d = r.minX - focused.maxX
        case .up: d = focused.minY - r.maxY
        default: d = r.minY - focused.maxY
        }
        return max(d, 0)
    }
    func weighted(_ r: CGRect) -> Int {
        let scale = PixelGrid.scale
        let a = Int(major(r) * scale)
        let b = Int((direction == .left || direction == .right ? focused.midY - r.midY : focused.midX - r.midX) * scale)
        return 13 * a * a + b * b
    }
    if !isCandidate(proposed) { return false }
    if !isCandidate(current) { return true }
    if beamBeats(focused, proposed, current, direction) { return true }
    if beamBeats(focused, current, proposed, direction) { return false }
    return weighted(proposed) < weighted(current)
}

private func beamBeats(_ source: CGRect, _ a: CGRect, _ b: CGRect, _ direction: FocusDirection) -> Bool {
    func inBeam(_ r: CGRect) -> Bool {
        direction == .left || direction == .right ? r.maxY > source.minY && r.minY < source.maxY : r.maxX > source.minX && r.minX < source.maxX
    }
    func inDirection(_ r: CGRect) -> Bool {
        switch direction {
        case .left: return source.minX >= r.maxX
        case .right: return source.maxX <= r.minX
        case .up: return source.minY >= r.maxY
        default: return source.maxY <= r.minY
        }
    }
    func major(_ r: CGRect) -> CGFloat {
        let d: CGFloat
        switch direction {
        case .left: d = source.minX - r.maxX
        case .right: d = r.minX - source.maxX
        case .up: d = source.minY - r.maxY
        default: d = r.minY - source.maxY
        }
        return max(d, 0)
    }
    func farEdge(_ r: CGRect) -> CGFloat {
        let d: CGFloat
        switch direction {
        case .left: d = source.minX - r.minX
        case .right: d = r.maxX - source.maxX
        case .up: d = source.minY - r.minY
        default: d = r.maxY - source.maxY
        }
        return max(d, 1 / PixelGrid.scale)
    }
    if inBeam(b) || !inBeam(a) { return false }
    if !inDirection(b) { return true }
    if direction == .left || direction == .right { return true }
    return major(a) < farEdge(b)
}
#endif
