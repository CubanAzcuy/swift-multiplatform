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
// Modified for SwiftMultiplatform: the part about rulers, for our layout nodes: a node keeps what it provides, and those who read a ruler are placed again when it moves. A placement block of a modifier that reads one runs once more while placing.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// What a layout (or one modifier's) provides.
final class RulerSource {
    private unowned let node: LayoutNode
    /// Its place in the modifier chain; the count is the content.
    let level: Int
    private var rulers: ((RulerScope) -> Void)?
    private var provided: ((Ruler) -> Bool)?, provider: ((RulerScope, Ruler) -> Void)?
    private var values: [ObjectIdentifier: (ruler: Ruler, value: CGFloat)] = [:]
    private var isNew = true

    init(_ node: LayoutNode, _ level: Int) { self.node = node; self.level = level }
    func update(_ r: MeasureResult) { rulers = r.rulers; provided = r.isRulerProvided; provider = r.rulerProvider }

    private func run(_ ctx: MeasureContext?, _ block: (RulerScope) -> Void) -> RulerScope {
        let s = RulerScope(node.levelCoordinates(level), node.layoutDirection)
        if let ctx { ctx.observer.layout(node) { block(s) } } else { block(s) }
        return s
    }
    func value(_ ruler: Ruler, _ ctx: MeasureContext?) -> CGFloat? {
        if let v = values[ObjectIdentifier(ruler)] { return v.value.isNaN ? nil : v.value }
        guard let provider, provided?(ruler) == true else { return nil }
        values.merge(run(ctx) { provider($0, ruler) }.values) { $1 }
        if values[ObjectIdentifier(ruler)] == nil { values[ObjectIdentifier(ruler)] = (ruler, .nan) }      // asked for, and not there now
        return value(ruler, ctx)
    }
    /// Its node is placed: whoever reads a ruler that is another now is placed again, right after.
    func placed(_ ctx: MeasureContext) {
        let old = values
        values = [:]
        if let rulers { values = run(ctx, rulers).values }
        else { for (_, v) in old where values[ObjectIdentifier(v.ruler)] == nil { _ = value(v.ruler, ctx) } }
        for (id, v) in values where old[id].map({ $0.value != v.value && !($0.value.isNaN && v.value.isNaN) }) ?? true { RulerReaders.invalidate(id, below: node) }
        for (id, _) in old where values[id] == nil { RulerReaders.invalidate(id, below: node) }
        if isNew { isNew = false; if let provided { RulerReaders.invalidate(below: node, provided) } }
    }
    /// Its layout provides none any more.
    func gone() { for id in values.keys { RulerReaders.invalidate(id, below: node) } }
}

enum RulerReaders {
    private struct Readers { let ruler: Ruler; var nodes: [ObjectIdentifier: LinkedNode]; var pruneAt = 16 }
    nonisolated(unsafe) private static var all: [ObjectIdentifier: Readers] = [:]
    static func add(_ ruler: Ruler, _ node: LayoutNode) {
        let id = ObjectIdentifier(ruler), key = ObjectIdentifier(node)
        if all[id] == nil {
            for (k, e) in all where !e.nodes.values.contains(where: { $0.value?.rootOwner != nil }) { all[k] = nil }
            all[id] = Readers(ruler: ruler, nodes: [key: LinkedNode(node)])
        } else if all[id]!.nodes[key]?.value !== node {
            all[id]!.nodes[key] = LinkedNode(node)
            if all[id]!.nodes.count > all[id]!.pruneAt {
                all[id]!.nodes = all[id]!.nodes.filter { $0.value.value?.rootOwner != nil }
                all[id]!.pruneAt = max(16, all[id]!.nodes.count * 2)
            }
        }
    }
    static func invalidate(_ id: ObjectIdentifier, below node: LayoutNode) {
        for w in all[id].map({ Array($0.nodes.values) }) ?? [] {
            var path: [LayoutNode] = [], n = w.value
            while let x = n, x !== node { path.append(x); n = x.parent }
            if n != nil { for x in path { x.needsPlacement = true } }
        }
    }
    static func invalidate(below node: LayoutNode, _ provided: (Ruler) -> Bool) {
        for (id, e) in all where provided(e.ruler) { invalidate(id, below: node) }
    }
}

extension PlacementScope {
    /// Compose's `Ruler.current(defaultValue)`: where the ruler is, in the coordinates of the layout being placed; `defaultValue` when
    /// nothing around provides it.
    public func current(_ ruler: Ruler, _ defaultValue: CGFloat) -> CGFloat {
        if let c = ruler.calculate { return c(self, defaultValue) }
        guard let parent else { return defaultValue }
        usesPosition()
        if isMeasuring { return defaultValue }          // where it is isn't known before it is placed
        RulerReaders.add(ruler, parent)
        var n: LayoutNode? = parent, from = level
        while let x = n {
            if let sources = x.rulerSources {
                // The innermost that provides it: by level, the highest first, with no arrays made.
                var limit = from
                while true {
                    var best: RulerSource?
                    for s in sources.values where s.level <= limit && s.level > best?.level ?? .min { best = s }
                    guard let s = best else { break }
                    if let v = s.value(ruler, ctx) { return ruler.calculateCoordinate(v, x.levelCoordinates(s.level), parent.levelCoordinates(level)) }
                    limit = s.level - 1
                }
            }
            if let s = x.windowRulers, let v = s.value(ruler, ctx) { return ruler.calculateCoordinate(v, x.levelCoordinates(s.level), parent.levelCoordinates(level)) }
            n = x.parent; from = .max
        }
        return defaultValue
    }
}
#endif
