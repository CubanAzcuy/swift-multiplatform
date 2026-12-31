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
// Modified for SwiftMultiplatform: translated to Swift; one implementation with and without a container.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
import SwiftMultiplatform

/// A shape that turns and changes into others while something short goes on.
public func LoadingIndicator(modifier: Modifier = .empty, color: Color? = nil, polygons: [RoundedPolygon] = LoadingIndicatorDefaults.IndeterminateIndicatorPolygons, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [modifier, color as Any, polygons]) {
        indicator(modifier, nil, color ?? LoadingIndicatorDefaults.indicatorColor, LoadingIndicatorDefaults.containerShape, polygons, file, line, column)
    }
}
/// A shape that changes into others as `progress` (read while drawing) goes from 0 to 1, for pull to refresh.
public func LoadingIndicator(progress: @escaping () -> Float, modifier: Modifier = .empty, color: Color? = nil, polygons: [RoundedPolygon] = LoadingIndicatorDefaults.DeterminateIndicatorPolygons, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [SameFunction(progress), modifier, color as Any, polygons]) {
        indicator(progress, modifier, nil, color ?? LoadingIndicatorDefaults.indicatorColor, LoadingIndicatorDefaults.containerShape, polygons, file, line, column)
    }
}
/// A loading indicator on a coloured circle.
public func ContainedLoadingIndicator(modifier: Modifier = .empty, containerColor: Color? = nil, indicatorColor: Color? = nil, containerShape: Shape? = nil,
                                      polygons: [RoundedPolygon] = LoadingIndicatorDefaults.IndeterminateIndicatorPolygons, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [modifier, containerColor as Any, indicatorColor as Any, containerShape as Any, polygons]) {
        typealias D = LoadingIndicatorDefaults
        indicator(modifier, containerColor ?? D.containedContainerColor, indicatorColor ?? D.containedIndicatorColor, containerShape ?? D.containerShape, polygons, file, line, column)
    }
}
public func ContainedLoadingIndicator(progress: @escaping () -> Float, modifier: Modifier = .empty, containerColor: Color? = nil, indicatorColor: Color? = nil, containerShape: Shape? = nil,
                                      polygons: [RoundedPolygon] = LoadingIndicatorDefaults.DeterminateIndicatorPolygons, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [SameFunction(progress), modifier, containerColor as Any, indicatorColor as Any, containerShape as Any, polygons]) {
        typealias D = LoadingIndicatorDefaults
        indicator(progress, modifier, containerColor ?? D.containedContainerColor, indicatorColor ?? D.containedIndicatorColor, containerShape ?? D.containerShape, polygons, file, line, column)
    }
}

private final class Morphs {
    let sequence: [Morph], scale: CGFloat
    init(_ polygons: [RoundedPolygon], circular: Bool) {
        precondition(polygons.count > 1, "indicatorPolygons should have, at least, two RoundedPolygons")
        let p = polygons.map { $0.normalized() }
        sequence = (0..<(circular ? p.count : p.count - 1)).map { Morph(p[$0], p[($0 + 1) % p.count]) }
        // Room to turn: the smallest that any of them needs.
        var s: Float = 1
        for q in polygons { let b = q.calculateBounds(), m = q.calculateMaxBounds(); s = min(s, max((b[2] - b[0]) / (m[2] - m[0]), (b[3] - b[1]) / (m[3] - m[1]))) }
        scale = CGFloat(s) * LoadingIndicatorDefaults.ActiveIndicatorScale
    }
    private let path = Path()
    func draw(_ d: DrawScope, _ index: Int, _ progress: Float, _ rotation: Float, _ color: Color) {
        d.rotate(CGFloat(rotation)) {
            path.rewind()
            path.addCubics(sequence[index].asCubics(progress), d.size, scale)
            d.drawPath(path, color: color)
        }
    }
}
/// By what the polygons are, as Kotlin's list: a caller may make the same ones again on each composition.
private struct PolygonsKey: Hashable {
    let polygons: [RoundedPolygon]
    init(_ p: [RoundedPolygon]) { polygons = p }
    static func == (a: Self, b: Self) -> Bool { a.polygons == b.polygons }
    func hash(into hasher: inout Hasher) { hasher.combine(polygons.count) }
}

private func container(_ modifier: Modifier, _ color: Color?, _ shape: Shape, _ file: StaticString, _ line: UInt, _ column: UInt, _ draw: @escaping (DrawScope) -> Void) {
    var m = modifier.size(LoadingIndicatorDefaults.ContainerWidth, LoadingIndicatorDefaults.ContainerHeight).fillMaxSize().clip(shape)
    if let color { m = m.background(color) }
    Box(m, contentAlignment: .center, file: file, line: line, column: column) {
        Spacer(Modifier.empty.aspectRatio(1, matchHeightConstraintsFirst: true).drawBehind(draw))
    }
}

private func indicator(_ progress: @escaping () -> Float, _ modifier: Modifier, _ containerColor: Color?, _ color: Color, _ shape: Shape, _ polygons: [RoundedPolygon],
                       _ file: StaticString, _ line: UInt, _ column: UInt) {
    let coerced = { let p = progress(); return p.isNaN ? 0 : min(max(p, 0), 1) }
    let morphs = remember(PolygonsKey(polygons), file: file, line: line, column: column) { Morphs(polygons, circular: false) }
    container(modifier.semantics(mergeDescendants: true) { _ in }.progressValue(coerced), containerColor, shape, file, line, column) { d in
        let p = coerced(), n = morphs.sequence.count, i = min(Int(Float(n) * p), n - 1)
        morphs.draw(d, i, p == 1 && i == n - 1 ? 1 : (p * Float(n)).truncatingRemainder(dividingBy: 1), -p * 180, color)
    }
}

private func indicator(_ modifier: Modifier, _ containerColor: Color?, _ color: Color, _ shape: Shape, _ polygons: [RoundedPolygon], _ file: StaticString, _ line: UInt, _ column: UInt) {
    let key = PolygonsKey(polygons)
    let morphs = remember(key, file: file, line: line, column: column) { Morphs(polygons, circular: true) }
    let progress = remember(file: file, line: line, column: column) { Animatable<Float>(0, converter: .float) }, turn = remember(file: file, line: line, column: column) { Animatable<Float>(0, converter: .float) }
    let target = remember(file: file, line: line, column: column) { mutableStateOf(Float(90)) }, index = remember(key, file: file, line: line, column: column) { mutableStateOf(0) }
    LaunchedEffect(key, 1, file: file, line: line, column: column) { _ in
        await turn.animateTo(360, animationSpec: .infiniteRepeatable(.tween(durationMillis: 4666, easing: LinearEasing)))
    }
    LaunchedEffect(key, 2, file: file, line: line, column: column) { _ in
        @MainActor func step() async {
            await progress.animateTo(1, animationSpec: .spring(dampingRatio: 0.6, stiffness: 200, visibilityThreshold: 0.1))
            if Task.isCancelled { return }
            index.value = (index.value + 1) % morphs.sequence.count
            progress.snapTo(0)
            target.value = (target.value + 90).truncatingRemainder(dividingBy: 360)
        }
        while !Task.isCancelled {
            async let morph: Void = step()
            try? await Task.sleep(nanoseconds: 650_000_000)
            await morph
        }
    }
    container(modifier.progressSemantics(), containerColor, shape, file, line, column) { d in
        let p = progress.asState.value
        morphs.draw(d, index.value, p, p * 90 + target.value + turn.asState.value, color)
    }
}

public enum LoadingIndicatorDefaults {
    public static let ContainerWidth: CGFloat = 48, ContainerHeight: CGFloat = 48, IndicatorSize: CGFloat = 38
    static let ActiveIndicatorScale = IndicatorSize / min(ContainerWidth, ContainerHeight)
    public static var containerShape: Shape { LoadingIndicatorTokens.containerShape(LocalMaterialShapes.current) }
    public static var indicatorColor: Color { LoadingIndicatorTokens.activeIndicatorColor(LocalMaterialColorScheme.current) }
    public static var containedIndicatorColor: Color { LoadingIndicatorTokens.containedActiveColor(LocalMaterialColorScheme.current) }
    public static var containedContainerColor: Color { LoadingIndicatorTokens.containedContainerColor(LocalMaterialColorScheme.current) }
    public static let IndeterminateIndicatorPolygons: [RoundedPolygon] = [MaterialShapes.SoftBurst, MaterialShapes.Cookie9Sided, MaterialShapes.Pentagon, MaterialShapes.Pill, MaterialShapes.Sunny,
                                                                         MaterialShapes.Cookie4Sided, MaterialShapes.Oval]
    public static let DeterminateIndicatorPolygons: [RoundedPolygon] = [MaterialShapes.Circle.rotated(360 / 20), MaterialShapes.SoftBurst]
}
#endif
