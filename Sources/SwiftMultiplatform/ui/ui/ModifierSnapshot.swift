/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if canImport(UIKit) || os(Android) || os(Linux)
import SwiftMultiplatformRuntime

/// Two modifiers are equal while their lambdas' boxes are, though a box may hold a new closure since: its generation says so.
/// A component that takes a modifier must then run, or the node never learns that it has to measure or draw again.
extension Modifier: ParameterSnapshot {
    public var parameterSnapshot: Any {
        guard hasLambdas || hasPlacementCallbacks else { return self }
        var generations = 0
        for e in elements {
            switch e {
            case .onSizeChanged(let l): generations &+= l.generation
            case .layout(let l): generations &+= l.generation
            case .offsetBlock(let l), .absoluteOffsetBlock(let l): generations &+= l.generation
            case .drawBehind(let l): generations &+= l.generation
            case .drawWithContent(let l): generations &+= l.generation
            case .drawWithCache(let l): generations &+= l.generation
            case .graphicsLayerBlock(let l): generations &+= l.generation
            default: break
            }
        }
        return Snapshotted(modifier: self, generations: generations)
    }

    private struct Snapshotted: Equatable { let modifier: Modifier; let generations: Int }
}
#endif

#if os(Android) || os(Linux)
/// So a `Text` with inline content, and every `Text` with none (an empty dictionary), can skip.
extension InlineTextContent: Equatable {
    public static func == (a: InlineTextContent, b: InlineTextContent) -> Bool {
        a.placeholder == b.placeholder && closuresEqual(in: Held(children: a.children), Held(children: b.children))
    }
    private struct Held { let children: (String) -> Void }
}

extension KeyboardActions: Equatable {
    public static func == (a: KeyboardActions, b: KeyboardActions) -> Bool {
        func same(_ x: (() -> Void)?, _ y: (() -> Void)?) -> Bool { SameClosure(f: x) == SameClosure(f: y) }
        return same(a.onDone, b.onDone) && same(a.onGo, b.onGo) && same(a.onNext, b.onNext) && same(a.onPrevious, b.onPrevious)
            && same(a.onSearch, b.onSearch) && same(a.onSend, b.onSend)
    }
}
#endif
