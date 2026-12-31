// Copyright 2023, Christopher Banes and the Haze project contributors
// SPDX-License-Identifier: Apache-2.0

// Modified for SwiftMultiplatform: translated to Swift. The drawing is per platform (HazeBlur.android.swift, HazeBlur.apple.swift).
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)
import SwiftMultiplatformRuntime
import SwiftMultiplatform

/// Compose's `rememberHazeState()`: what sources and effects share.
public func rememberHazeState(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> HazeState {
    remember(file: file, line: line, column: column) { HazeState() }
}

/// The areas that effects can blur.
public final class HazeState {
    private let version = mutableStateOf(0)
    private var all: [HazeArea] = []
    public init() {}
    var areas: [HazeArea] { _ = version.value; return all }
    func addArea(_ a: HazeArea) { all.append(a); version.value += 1 }
    func removeArea(_ a: HazeArea) { all.removeAll { $0 === a }; version.value += 1 }
}

/// One source: where it is and what it draws.
final class HazeArea {
    let bounds = mutableStateOf(CGRect.null)
    let zIndex: MutableState<CGFloat>, key: MutableState<AnyHashable?>
    /// The layer that holds the drawing, where the platform has such a thing.
    let layer = mutableStateOf(Int32(0))
    init(_ z: CGFloat, _ k: AnyHashable?) { zIndex = mutableStateOf(z); key = mutableStateOf(k) }
}

public extension Modifier {
    /// Draws this content as usual and makes it available to `hazeBlur` with the same `state`.
    ///
    /// - Parameters:
    ///   - zIndex: orders overlapping sources. An effect inside a source blurs only those with a lower one.
    ///   - key: for picking sources with `HazeSourceSelection.where`.
    __consuming func hazeSource(_ state: HazeState, zIndex: CGFloat = 0, key: AnyHashable? = nil) -> Modifier {
        let m = then(HazeSourceElement(state: state, zIndex: zIndex, key: key))
        #if os(Android) || os(Linux)
        return m.graphicsLayer(GraphicsLayerScope()).then(HazeSourceLayerElement())
        #else
        return m
        #endif
    }
}

let hazeSourceKey = AnyHashable("haze.source")

struct HazeSourceElement: ModifierNodeElement {
    let state: HazeState, zIndex: CGFloat, key: AnyHashable?
    static func == (a: Self, b: Self) -> Bool { a.state === b.state && a.zIndex == b.zIndex && a.key == b.key }
    func create() -> HazeSourceNode { HazeSourceNode(state, zIndex, key) }
    func update(_ n: HazeSourceNode) {
        if n.state !== state { n.state.removeArea(n.area); n.state = state; state.addArea(n.area) }
        if n.area.zIndex.value != zIndex { n.area.zIndex.value = zIndex }
        if n.area.key.value != key { n.area.key.value = key }
    }
}

final class HazeSourceNode: ModifierNode, TraversableNode, GlobalPositionAwareModifierNode {
    var state: HazeState
    let area: HazeArea
    var traverseKey: AnyHashable { hazeSourceKey }
    init(_ s: HazeState, _ z: CGFloat, _ k: AnyHashable?) { state = s; area = HazeArea(z, k) }
    override func onAttach() { state.addArea(area) }
    override func onDetach() { state.removeArea(area); area.bounds.value = .null }
    func onGloballyPositioned(_ c: LayoutCoordinates) { if area.bounds.value != c.layoutRect { area.bounds.value = c.layoutRect } }
}
#endif
