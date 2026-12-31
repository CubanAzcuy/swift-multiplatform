#if canImport(UIKit)
import UIKit
import simd
import SwiftMultiplatform

// SwiftUI's Liquid Glass API: `Glass`, `glassEffect(_:in:)`, `GlassEffectContainer`, `glassEffectID`,
// `glassEffectUnion`, `glassEffectTransition`.
//
// UIKit stacks several Core Animation layers that share one distance field (backdrop, refraction, blur, colour split,
// highlight). Here the renderer owns the whole scene, so a glass surface is one draw command: it copies what was drawn
// beneath it and one shader does all of that from the same distance field. A container passes all its shapes to that
// one command, which is what lets them flow into each other.

/// SwiftUI's `Glass`: the material, its tint and whether it reacts to touch.
public struct Glass: Equatable {
    enum Variant { case regular, clear, identity }
    var variant: Variant
    var tintColor: Color?
    var isInteractive = false
    /// Set by `blur(_:)`; nil is Apple's own for the material.
    var customBlur: CGFloat?
    /// Lies flat: without a shadow, and in light mode without an edge, as the glass buttons of Apple TV.
    var isFlat = false
    var blurRadius: CGFloat { customBlur ?? (variant == .clear ? GlassLook.clearBlur : GlassLook.regularBlur) }

    /// Frosted glass that keeps what lies on it legible.
    public static let regular = Glass(variant: .regular)
    /// See-through glass, for use over photos and video.
    public static let clear = Glass(variant: .clear)
    /// No effect at all.
    public static let identity = Glass(variant: .identity)

    public func tint(_ color: Color?) -> Glass { var g = self; g.tintColor = color; return g }
    public func interactive(_ isEnabled: Bool = true) -> Glass { var g = self; g.isInteractive = isEnabled; return g }

    /// How much the glass blurs what lies behind it, in points (0...25): 0 is a clear lens, 4 is `.regular`, 1 is `.clear`. SwiftUI has no
    /// such control. Shapes of a container flow together only with the same blur. Reduce Transparency still blurs by 20 at least.
    public func blur(_ radius: CGFloat) -> Glass { var g = self; g.customBlur = min(max(radius, 0), 25); return g }

    /// The colour laid over the refracted backdrop.
    func veil(dark: Bool, large: Bool = false) -> Color {
        if let tintColor { return tintColor.copy(alpha: tintColor.alpha * GlassLook.tintStrength) }
        if large, variant == .regular { return GlassLook.largeVeil(dark) }
        return variant == .clear ? GlassLook.clearVeil(dark) : GlassLook.regularVeil(dark)
    }

    /// Glass with its `tone`: small shapes adapt, large ones have a denser veil. A tint stays; only what lies on it turns.
    func toned(_ spec: GlassSpec, _ tone: GlassTone, size: CGSize) -> GlassSpec {
        #if os(tvOS)
        return spec         // glass doesn't adapt there: `GlassLook` has its measured look
        #else
        var g = spec
        if tone.adapts(to: size) {
            g.probe = tone.probe
            if tintColor == nil { g.tone = tone.amount.asState.value; g.tint = Color(1, 1, 1, 0) }
        } else if tintColor == nil {
            g.tint = GlassLook.largeVeil(spec.dark); g.saturation = GlassLook.largeSaturation
        }
        return g
        #endif
    }

    func spec(rect: CGRect, shape: Shape, dark: Bool, contrast: Float) -> GlassSpec {
        let short = min(rect.width, rect.height)
        var spec = GlassSpec(rect: rect, radii: shape.radii(for: rect.size), cornerStyle: shape.cornerStyle,
                         blur: blurRadius,
                         refraction: GlassLook.bend(short), bezel: GlassLook.rounding(short, clear: variant == .clear),
                         tint: veil(dark: dark), saturation: GlassLook.saturation, highlight: variant == .clear ? 0.55 : dark ? 0.2 : 0.16,
                         dispersion: 0, dark: dark, highContrast: contrast, rimWidth: 1,
                         shadow: variant == .clear ? 0 : dark ? 0.05 : 0.12, shadowRadius: 10.5, shadowOffset: 6)
        spec.adaptsToSetting = variant != .clear
        if isFlat { spec.shadow = 0; if !dark { spec.highlight = 0 } }
        return spec
    }
}

/// How the glass looks, measured on iOS 26.5 against SwiftUI's (`GlassScreen`).
enum GlassLook {
    static let regularBlur: CGFloat = 4, clearBlur: CGFloat = 2.5
    /// How far the edge bends what is behind it, and how wide that edge is. Fitted to pictures of SwiftUI's glass over lines of text
    /// (`GlassPages.Joins`): Apple's glass reaches far in, and doesn't split colours.
    static func bend(_ short: CGFloat) -> CGFloat { min(60, short * 0.95) }
    static func rounding(_ short: CGFloat, clear: Bool) -> CGFloat { min(clear ? 20 : 14, short * 0.45) }
    static let saturation: Float = 1.35
    static let tintStrength: Float = 0.98
    /// Shapes too large to adapt (short side over 64), fitted over white, gray, black and orange.
    static func largeVeil(_ dark: Bool) -> Color { dark ? Color(0.12, 0.12, 0.12, 0.73) : Color(0.96, 0.96, 0.96, 0.736) }
    static let largeSaturation: Float = 2.3
    #if os(tvOS)
    static let darkVeil = Color(0.158, 0.158, 0.158, 0.62), lightVeil = Color(1, 1, 1, 0.85)       // 25 of 255 on black; not seen on white
    #else
    static let darkVeil = Color(0.22, 0.23, 0.25, 0.62), lightVeil = Color(1, 1, 1, 0.6)
    #endif
    static func regularVeil(_ dark: Bool) -> Color { dark ? darkVeil : lightVeil }
    static func clearVeil(_ dark: Bool) -> Color { dark ? Color(0, 0, 0, 0.1) : Color(1, 1, 1, 0.08) }
}

/// SwiftUI's `GlassEffectTransition`: how a glass shape comes and goes inside a `GlassEffectContainer`.
public enum GlassEffectTransition: Equatable {
    /// Flows out of, and back into, the nearest shape within the container's spacing (the default).
    case matchedGeometry
    /// Fades in place.
    case materialize
    /// Appears at once.
    case identity
}

public extension Modifier {
    /// SwiftUI's `.glassEffect(_:in:)`: Liquid Glass behind the content, a capsule unless `shape` says otherwise.
    /// Inside a `GlassEffectContainer` the shape joins the container's.
    __consuming func glassEffect(_ glass: Glass = .regular, in shape: Shape = .capsule, isEnabled: Bool = true,
                     file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> Modifier {
        let toned = TV.isOn || Mac.isOn ? nil : rememberGlassTone(isShape: true, file: file, line: line, column: column)
        guard isEnabled, glass.variant != .identity else { LocalGlassContainer.current?.forgetLast(); return glassInk(toned, active: false) }
        let adapts = glass.variant == .regular, tone = adapts ? toned : nil
        let dark = LocalColorScheme.current.isDark
        let contrast: Float = UIAccessibility.isDarkerSystemColorsEnabled ? 1 : 0
        if let container = LocalGlassContainer.current {
            return container.join(focusShape(shape), glass, shape, tone: tone, file: file, line: line, column: column).glassInk(toned, active: adapts)
        }
        if glass.isInteractive {
            return interactiveGlassModifier(self, shape, tint: nil, prominent: false, dark: dark, highContrast: contrast,
                                            glass: glass, tone: tone, file: file, line: line, column: column).glassInk(toned, active: adapts)
        }
        return focusShape(shape).drawBehind { s in
            let spec = glass.spec(rect: CGRect(origin: .zero, size: s.size), shape: s.resolved(shape), dark: dark, contrast: contrast)
            s.drawGlass(tone.map { glass.toned(spec, $0, size: s.size) } ?? spec)
        }.glassInk(toned, active: adapts)
    }

    /// SwiftUI's `.glassEffectID(_:in:)`, after `.glassEffect`: a shape that disappears while one with the same ID
    /// appears turns into it.
    __consuming func glassEffectID(_ id: AnyHashable, in namespace: AnyHashable) -> Modifier {
        LocalGlassContainer.current?.configureLast { $0.id = GlassKey(id: id, namespace: namespace) }
        return self
    }

    /// SwiftUI's `.glassEffectUnion(id:namespace:)`, after `.glassEffect`: all shapes with the same ID become one.
    __consuming func glassEffectUnion(id: AnyHashable?, namespace: AnyHashable) -> Modifier {
        LocalGlassContainer.current?.configureLast { $0.union = id.map { GlassKey(id: $0, namespace: namespace) } }
        return self
    }

    /// SwiftUI's `.glassEffectTransition(_:)`, after `.glassEffect`.
    __consuming func glassEffectTransition(_ transition: GlassEffectTransition) -> Modifier {
        LocalGlassContainer.current?.configureLast { $0.transition = transition }
        return self
    }
}

public extension Shape {
    /// SwiftUI's `.capsule`.
    static let capsule = Shape.rounded(percent: 50)
    /// SwiftUI's `.rect(cornerRadius:)` (continuous corners).
    static func rect(cornerRadius: CGFloat) -> Shape { .continuous(cornerRadius) }
}

/// SwiftUI's `GlassEffectContainer(spacing:content:)`. The glass of everything inside is drawn together, below the
/// content: shapes nearer to each other than `spacing` flow into one, tints blend where they meet, and shapes that come
/// or go split off from, or melt into, their neighbour.
public func GlassEffectContainer(spacing: CGFloat? = nil, modifier: Modifier = .empty, contentAlignment: Alignment = .topStart,
                                 file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                                 content: @escaping () -> Void) {
    let scope = rememberCoroutineScope(file: file, line: line, column: column)
    let container = remember(file: file, line: line, column: column) { GlassContainerState(scope: scope) }
    let dark = LocalColorScheme.current.isDark
    let contrast: Float = UIAccessibility.isDarkerSystemColorsEnabled ? 1 : 0
    container.spacing = max(0, spacing ?? 8)
    Box(modifier
            .onGloballyPositioned(file: file, line: line, column: column) { container.moved(to: $0.layoutRect.origin) }
            .drawBehind { s in container.draw(s, dark: dark, contrast: contrast) },
        contentAlignment: contentAlignment, file: file, line: line, column: column) {
        CompositionLocalProvider(LocalGlassContainer.provides(container), content: content)
    }
}

let LocalGlassContainer = staticCompositionLocalOf { nil as GlassContainerState? }

struct GlassKey: Hashable { var id: AnyHashable, namespace: AnyHashable }

/// One glass shape in a container.
final class GlassEntry {
    var glass = Glass.regular, shape = Shape.capsule, tone: GlassTone?
    var id: GlassKey?, union: GlassKey?
    /// The node and chain index it's on, for concentric corners.
    let anchor = NodeAnchor()
    var element = 0
    var transition = GlassEffectTransition.matchedGeometry
    let interaction = InteractiveGlassState(config: InteractiveGlassConfig())
    /// Where it was laid out (root points); nil until then.
    var frame: CGRect?
    /// 0 = still at `origin` (or invisible), 1 = in its own place.
    let presence = Animatable(Float(1), converter: .float)
    /// The shape with the same ID it turns out of.
    var origin: CGRect?
    /// The neighbour it grows out of, or shrinks into, wherever that is right now.
    var parent: GlassEntry?
    var leaving = false
    /// The content's last drawing. It outlives the node, so what's on a leaving shape can fade with it.
    var content: RenderNode?
    /// How far it still is from its place after shapes came or went: `shift` × `shifting`.
    var shift = CGSize.zero
    let shifting = Animatable(Float(0), converter: .float)

    /// The rectangle to draw this frame.
    var shown: CGRect? {
        guard var frame else { return nil }
        let s = CGFloat(shifting.asState.value)
        frame = frame.offsetBy(dx: shift.width * s, dy: shift.height * s)
        let p = CGFloat(presence.asState.value)
        func mix(_ a: CGFloat, _ b: CGFloat) -> CGFloat { a + (b - a) * p }
        if let from = parent?.shown {
            // It moves faster than it shrinks, so it stays joined to its neighbour (measured on iOS 26: at 46 % of the way it still has 60 % of its size).
            let size = pow(max(0, p), 0.65), w = max(1, frame.width * size), h = max(1, frame.height * size)
            return CGRect(x: mix(from.midX, frame.midX) - w / 2, y: mix(from.midY, frame.midY) - h / 2, width: w, height: h)
        }
        guard let origin else { return frame }
        return CGRect(x: mix(origin.minX, frame.minX), y: mix(origin.minY, frame.minY),
                      width: max(1, mix(origin.width, frame.width)), height: max(1, mix(origin.height, frame.height)))
    }
}

/// The shapes of one `GlassEffectContainer`.
final class GlassContainerState {
    private let scope: TaskScope
    var spacing: CGFloat = 8
    private(set) var entries: [GlassEntry] = []
    private var origin = CGPoint.zero
    @WeakNode private var node: LayoutNode?
    /// Bumped whenever a shape moves, comes or goes; read while drawing.
    private let version = mutableStateOf(0)
    /// A shape came or went since the last drawing: the others glide to their new places instead of jumping.
    private var regrouping = false
    /// Shapes that were there in the first drawing don't animate in.
    private var drawn = false
    /// The entry the modifier chain being built has just created: `.glassEffectID` & co. apply to it.
    private var last: GlassEntry?

    /// SwiftUI's default animation (0.5 s, no bounce). A bounce would carry a leaving shape through its neighbour and out on the other side.
    static let flow = AnimationSpec.spring(dampingRatio: 1, stiffness: 158, visibilityThreshold: 0.001)

    init(scope: TaskScope) { self.scope = scope }

    /// A `.glassEffect` that made no shape: what follows it is not the previous sibling's.
    func forgetLast() { last = nil }

    func configureLast(_ change: @escaping (GlassEntry) -> Void) {
        guard let entry = last else { return }
        SideEffect {
            let id = entry.id, union = entry.union, transition = entry.transition
            change(entry)
            // Only a change redraws the container.
            if entry.id != id || entry.union != union || entry.transition != transition { self.changed() }
        }
    }

    /// The part of `.glassEffect` that stays on the child: it reports its place and reacts to touch.
    func join(_ base: Modifier, _ glass: Glass, _ shape: Shape, tone: GlassTone? = nil, file: StaticString, line: UInt, column: UInt) -> Modifier {
        let entry = remember(file: file, line: line, column: column) { GlassEntry() }
        last = entry
        entry.interaction.scope = scope
        SideEffect {
            guard entry.glass != glass || entry.shape != shape || entry.tone !== tone else { return }
            entry.glass = glass; entry.shape = shape; entry.tone = tone
            self.changed()
        }
        DisposableEffect(true, file: file, line: line, column: column) {
            self.entries.append(entry)
            self.regrouping = self.drawn
            return { self.leave(entry) }
        }
        // Concentric corners are worked out by the node that has the glass; its layer is kept for leaving.
        entry.element = base.elements.count
        let anchored = base.then(NodeAnchor.Element(anchor: entry.anchor))
        let m = anchored.onGloballyPositioned(file: file, line: line, column: column) { self.place(entry, $0.layoutRect) }
            .graphicsLayer { g in
                // The content fades in as its glass splits off, and follows the glass under a finger.
                let p = CGFloat(min(1, max(0, entry.presence.asState.value)))
                // Out of a neighbour, the content only shows once its glass has come out: before that it would lie on the neighbour.
                g.alpha = entry.parent == nil ? p : max(0, (p - 0.5) * 2)
                if entry.glass.isInteractive { entry.interaction.applyTransform(to: &g) }
                guard let frame = entry.frame, let shown = entry.shown, frame.width > 0, entry.origin == nil, shown != frame else { return }
                g.translationX += shown.midX - frame.midX; g.translationY += shown.midY - frame.midY
                if entry.parent != nil {
                    g.scaleX *= shown.width / frame.width; g.scaleY *= shown.width / frame.width
                    if p < 0.95 { g.renderEffect = BlurEffect((1 - p) * 6, (1 - p) * 6, .decal) }
                }
            }
        return glass.isInteractive ? m.glassTouch(entry.interaction) : m
    }

    private func changed() {
        version.value += 1
        node?.invalidateDrawContent()      // in this very frame: layout has run, drawing comes next
    }

    func moved(to p: CGPoint) {
        guard p != origin else { return }
        origin = p
        changed()
    }

    private func place(_ entry: GlassEntry, _ frame: CGRect) {
        guard frame != entry.frame else { return }
        let isNew = entry.frame == nil
        if regrouping, !entry.leaving, let old = entry.frame { MainActor.assumeIsolated { glide(entry, from: old, to: frame) } }
        entry.frame = frame
        entry.interaction.size = frame.size
        if isNew, drawn { MainActor.assumeIsolated { enter(entry) } }
        changed()
    }

    /// The nearest shape that stays and rests, reached over shapes no further apart than the container's spacing.
    private func neighbour(of entry: GlassEntry) -> GlassEntry? {
        var reached = [entry], rest = entries.filter { $0 !== entry && $0.frame != nil }, i = 0
        while i < reached.count {
            guard let f = reached[i].frame else { return nil }
            let near = rest.map { ($0, Self.gap($0.frame!, f)) }.filter { $0.1 <= max(spacing, 1) }.sorted { $0.1 < $1.1 }.map(\.0)
            if let found = near.first(where: { !$0.leaving && $0.parent == nil && $0.origin == nil }) { return found }
            rest.removeAll { r in near.contains { $0 === r } }
            reached += near
            i += 1
        }
        return nil
    }

    /// Keeps `entry` where it is drawn and lets it glide to its new place.
    @MainActor private func glide(_ entry: GlassEntry, from old: CGRect, to new: CGRect) {
        let s = CGFloat(entry.shifting.value)
        entry.shift = CGSize(width: entry.shift.width * s + old.midX - new.midX, height: entry.shift.height * s + old.midY - new.midY)
        guard abs(entry.shift.width) + abs(entry.shift.height) > 0.5 else { entry.shift = .zero; return }
        entry.shifting.snapTo(1)
        _ = scope.launch { await entry.shifting.animateTo(0, animationSpec: Self.flow) }
    }

    @MainActor private func enter(_ entry: GlassEntry) {
        guard entry.transition != .identity else { return }
        if let id = entry.id, let old = entries.first(where: { $0.leaving && $0.id == id }) {
            entry.origin = old.shown                                   // same ID: the old shape turns into this one
            entries.removeAll { $0 === old }
        } else {
            entry.parent = entry.transition == .matchedGeometry ? neighbour(of: entry) : nil
        }
        entry.presence.snapTo(0)
        _ = scope.launch {
            await entry.presence.animateTo(1, animationSpec: Self.flow)
            guard !entry.leaving else { return }
            entry.origin = nil; entry.parent = nil
        }
    }

    private func leave(_ entry: GlassEntry) {
        entry.leaving = true
        regrouping = drawn
        guard drawn, entry.frame != nil, entry.transition != .identity else {
            entries.removeAll { $0 === entry }
            return changed()
        }
        if entry.parent == nil { entry.parent = entry.transition == .matchedGeometry ? neighbour(of: entry) : nil }
        // A shape that went a moment earlier may have picked this one to shrink into: it goes where this one goes, or it would lag behind.
        for e in entries where e.leaving && e.parent === entry { e.parent = entry.parent }
        entry.origin = nil
        changed()
        _ = scope.launch {
            await entry.presence.animateTo(0, animationSpec: Self.flow)
            entry.parent = nil
            self.entries.removeAll { $0 === entry }
            self.changed()
        }
    }

    static func gap(_ a: CGRect, _ b: CGRect) -> CGFloat {
        hypot(max(0, max(a.minX - b.maxX, b.minX - a.maxX)), max(0, max(a.minY - b.maxY, b.minY - a.maxY)))
    }

    /// One shape to draw: an entry, or all entries of a union.
    struct Piece {
        var rect: CGRect, glass: Glass, shape: Shape, alpha: Float
        var interaction: InteractiveGlassState?, tone: GlassTone?
    }

    func pieces() -> [Piece] {
        var out: [Piece] = [], unions: [GlassKey: Int] = [:]
        for e in entries {
            guard var r = e.shown else { continue }
            r = r.offsetBy(dx: -origin.x, dy: -origin.y)
            if e.glass.isInteractive { r = e.interaction.transformed(r) }
            // A shape with something to flow from or into stays solid; one without fades.
            let alpha = e.origin == nil && e.parent == nil ? min(1, max(0, e.presence.asState.value)) : 1
            if let u = e.union {
                if let i = unions[u] { out[i].rect = out[i].rect.union(r); continue }
                unions[u] = out.count
            }
            let shape = e.anchor.layoutNode?.resolved(e.shape, element: e.element) ?? e.shape
            out.append(Piece(rect: r, glass: e.glass, shape: shape, alpha: alpha, interaction: e.glass.isInteractive ? e.interaction : nil, tone: e.tone))
        }
        return out
    }

    /// Groups of shapes that can touch: same material, chained by gaps within the spacing.
    static func groups(_ pieces: [Piece], spacing: CGFloat) -> [[Piece]] {
        var rest = pieces, out: [[Piece]] = []
        while !rest.isEmpty {
            var group = [rest.removeFirst()], i = 0
            while i < group.count {
                let near = { (p: Piece) in
                    p.glass.variant == group[i].glass.variant && p.glass.blurRadius == group[i].glass.blurRadius && p.alpha == group[i].alpha && gap(p.rect, group[i].rect) <= spacing
                }
                let hits = rest.filter(near)
                rest.removeAll(where: near)
                group += hits
                i += 1
            }
            // One draw command takes `GlassSpec.maxShapes`.
            for start in stride(from: 0, to: group.count, by: GlassSpec.maxShapes) {
                out.append(Array(group[start..<min(group.count, start + GlassSpec.maxShapes)]))
            }
        }
        return out
    }

    func draw(_ s: DrawScope, dark: Bool, contrast: Float) {
        _ = version.value
        drawn = true; regrouping = false
        node = s.recorder.node
        for var group in Self.groups(pieces(), spacing: spacing) {
            // The touch light belongs to one shape: the one under the finger goes first.
            if let lit = group.indices.max(by: { light(group[$0]) < light(group[$1]) }), light(group[lit]) > 0 { group.swapAt(0, lit) }
            let first = group[0]
            var spec = first.glass.spec(rect: first.rect, shape: first.shape, dark: dark, contrast: contrast)
            spec.alpha = first.alpha
            first.interaction?.light(&spec)
            spec.more = group.dropFirst().map {
                GlassSpec.More(rect: $0.rect, radii: $0.shape.radii(for: $0.rect.size), cornerStyle: $0.shape.cornerStyle,
                               tint: $0.glass.veil(dark: dark))
            }
            spec.spacing = spacing
            // Glass that flows together turns together, by what lies behind the group.
            if let lead = group.first(where: { $0.tone != nil && $0.glass.tintColor == nil }) ?? group.first(where: { $0.tone != nil }), let tone = lead.tone {
                tone.followers = group.compactMap(\.tone).filter { $0 !== tone }
                for f in tone.followers { f.followers = [] }     // a former lead's list would hold this one, and be held by it
                let toned = lead.glass.toned(spec, tone, size: lead.rect.size)
                spec.tone = toned.tone; spec.probe = toned.probe; spec.saturation = toned.saturation
                if first.glass.tintColor == nil { spec.tint = toned.tint }
                for (i, p) in group.dropFirst().enumerated() where p.glass.tintColor == nil { spec.more[i].tint = toned.tint }
            }
            s.drawGlass(spec, topLeft: first.rect.origin, size: first.rect.size)
        }
        for e in entries {
            // A leaving shape's node is gone, but its layer block still moves, blurs and fades the drawing with the glass.
            if e.leaving { if let layer = e.content { s.recorder.addLayer(layer) }; continue }
            e.content = e.anchor.layoutNode?.layers.first { if case .element(let k) = $0.role { k > e.element } else { false } }
        }
    }

    private func light(_ p: Piece) -> Float { p.interaction?.pressAnim.asState.value ?? 0 }
}
#endif
