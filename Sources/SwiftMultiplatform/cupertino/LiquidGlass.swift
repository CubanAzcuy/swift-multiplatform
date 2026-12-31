#if canImport(UIKit)
import UIKit
import simd

// MARK: - Liquid lens (iOS 26 `_UILiquidLensView` physics)

/// Tuning for a Liquid Glass lens that lifts under a finger, stretches with drag speed and jiggles to rest.
/// Shared by the Switch thumb, Slider thumb, segmented-control pill and floating tab pill.
///
/// Measured frame by frame on the native controls (iOS 26.5, identical drags at 150-1800 pt/s, `CompareGlassUITests`):
/// - the lens doesn't stick to the finger, it follows on a critically damped spring;
/// - its length follows its own velocity, sign included, on an underdamped spring: moving right it gets longer and
///   flatter, moving left shorter and taller, and when it stops it swings to the opposite shape and back;
/// - it keeps its area and never moves up or down;
/// - past the end of the track the whole lens gives a little, like a rubber band.
public struct LiquidLensConfig: Equatable {
    /// How much the lens grows (points) when fully lifted.
    public var liftedGrowth: CGSize
    /// Relative change in length per pt/s of the lens' velocity, and the most it aims for (the spring overshoots it).
    public var stretchPerSpeed: Float = 0.0002
    public var maxStretch: Float = 0.15
    /// The stretch spring: once the lens stops it swings back once and rests within about 0.6 s.
    public var stretchStiffness: Float = 200, stretchDamping: Float = 0.22
    /// The spring that follows the finger, and the softer one for a flight to a tapped place (both critically damped).
    public var followStiffness: Float = 1300, flightStiffness: Float = 400
    /// The furthest (points) the lens gives past an end of the track.
    public var overpull: CGFloat
    /// Size of the content seen through the lens: 1 = unchanged (slider), < 1 = drawn smaller, so the lens
    /// wraps around it (switch, segmented control).
    public var contentScale: Float
    /// How far (points) the edge bends the content behind it: letters and lines that cross it flare out into a rainbow.
    public var rimReach: CGFloat
    /// How far the colors part at the edge; > 0: blue bends most, < 0: red does.
    public var dispersion: Float
    /// White added by the outline (dark mode) and across the interior.
    public var rimLight: Float, veil: Float
    /// Lift in on press: quick, slightly underdamped swell.
    public var pressInSpec = AnimationSpec.spring(dampingRatio: 0.72, stiffness: 480, visibilityThreshold: 0.001)
    /// Condense back on release (~0.32 s, so the first swing of the jiggle is still visible in the glass).
    public var releaseOutSpec = AnimationSpec.spring(dampingRatio: 0.88, stiffness: 420, visibilityThreshold: 0.001)

    public init(liftedGrowth: CGSize, overpull: CGFloat = 7, contentScale: Float = 1, rimReach: CGFloat = 10, dispersion: Float = 0.22,
                rimLight: Float = 0.2, veil: Float = 0.08) {
        self.liftedGrowth = liftedGrowth
        self.overpull = overpull
        self.contentScale = contentScale
        self.rimReach = rimReach
        self.dispersion = dispersion
        self.rimLight = rimLight
        self.veil = veil
    }

    /// The length the lens aims for while it moves at `velocity` pt/s (relative, < 0 = shorter).
    public func stretch(for velocity: Float) -> Float { maxStretch <= 0 ? 0 : maxStretch * tanh(stretchPerSpeed * velocity / maxStretch) }

    /// UISwitch thumb: the track is 0.76x as high inside the lens, and the edge bends far enough to show it again as a
    /// band about 2 pt high along the top and bottom.
    public static let switchThumb = LiquidLensConfig(liftedGrowth: CGSize(width: 20, height: 14), contentScale: 0.76, rimReach: 20,
                                                     dispersion: -0.22, veil: 0.1)
    /// UISlider thumb: the track keeps its size; the rim takes the color of the filled side.
    public static let sliderThumb = LiquidLensConfig(liftedGrowth: CGSize(width: 20, height: 13), rimReach: 13)
    /// The Mac's knobs (macOS 26.5, held with the mouse): clear glass 1.56 x 1.5 times the switch's knob and 1.25 times the slider's. They keep
    /// their shape while they move, don't give past an end and settle without a swing.
    static func macKnob(_ knob: CGSize, slider: Bool) -> LiquidLensConfig {
        var c = LiquidLensConfig(liftedGrowth: slider ? CGSize(width: 5, height: 4) : CGSize(width: knob.width * 0.56, height: knob.height * 0.5), overpull: 0,
                                 contentScale: slider ? 1 : 0.7, rimReach: slider ? 6 : 12, dispersion: slider ? 0.22 : -0.22, veil: slider ? 0.08 : 0.1)
        c.maxStretch = 0
        c.followStiffness = 6000
        c.pressInSpec = .spring(dampingRatio: 1, stiffness: 600, visibilityThreshold: 0.001)
        c.releaseOutSpec = .spring(dampingRatio: 1, stiffness: 600, visibilityThreshold: 0.001)
        return c
    }
    /// The selection of a Mac selector made of glass: spills a little past the track, keeps its shape, no swing.
    static let macPill: LiquidLensConfig = {
        var c = LiquidLensConfig(liftedGrowth: CGSize(width: 12, height: 8), overpull: 0, contentScale: 0.9, rimReach: 8, rimLight: 0.4, veil: 0)
        c.maxStretch = 0
        c.followStiffness = 6000; c.flightStiffness = 600
        c.pressInSpec = .spring(dampingRatio: 1, stiffness: 600, visibilityThreshold: 0.001)
        c.releaseOutSpec = .spring(dampingRatio: 1, stiffness: 600, visibilityThreshold: 0.001)
        return c
    }()
    /// UISegmentedControl selection: a tall lens that spills past the track, the track 0.82x as high inside, no veil
    /// and a crisper outline.
    public static let segmentedPill = LiquidLensConfig(liftedGrowth: CGSize(width: 23, height: 14), overpull: 15,
                                                       contentScale: 0.82, rimLight: 0.62, veil: 0)
    /// Floating tab-bar pill.
    public static let tabPill = LiquidLensConfig(liftedGrowth: CGSize(width: 12, height: 8))
    /// The top tab bar of an iPad: there in a tenth of a second, as glass.
    static let padPill: LiquidLensConfig = {
        var c = LiquidLensConfig(liftedGrowth: CGSize(width: 18, height: 10))
        c.flightStiffness = 900
        c.pressInSpec = .spring(dampingRatio: 0.8, stiffness: 900, visibilityThreshold: 0.001)
        return c
    }()

    /// Rubber band for a finger `distance` points past the end of the track: the first points show at once,
    /// then it approaches `overpull` and never passes it.
    public func overpull(for distance: CGFloat) -> CGFloat {
        guard overpull > 0 else { return 0 }
        let d = distance * 0.35
        return overpull * d / (overpull + abs(d))
    }

    /// The lens rectangle: longer = flatter, shorter = taller, about its centre.
    public func rect(center: CGPoint, restSize: CGSize, lift: CGFloat, elongation: CGFloat) -> CGRect {
        let scale = max(0.7, min(1.4, 1 + elongation))
        let w = (restSize.width + liftedGrowth.width * lift) * scale
        let h = (restSize.height + liftedGrowth.height * lift) / scale
        return CGRect(x: center.x - w / 2, y: center.y - h / 2, width: w, height: h)
    }
}

/// A spring that chases a target which keeps moving, such as a finger. `Animatable.animateTo` restarts its clock
/// on every call and makes no progress on its first frame, so retargeting it with each touch event leaves the
/// value standing still until the finger pauses, then lets it jump. This one keeps running; a new target only
/// changes where it is heading. Read `asState` in the draw phase only.
public final class FollowSpring {
    private let state = mutableStateOf(Float(0))
    private let scope: () -> TaskScope?
    private var task: Task<Void, Never>?
    public private(set) var velocity: Float = 0
    public private(set) var target: Float = 0
    private var dampingRatio: Float = 1, stiffness: Float = 400, threshold: Float = 0.001

    init(scope: @escaping () -> TaskScope?) { self.scope = scope }

    public var asState: MutableState<Float> { state }
    public var value: Float { state.value }

    /// Heads for `target` on `spec` (a spring), keeping the current value and velocity.
    @MainActor public func follow(_ target: Float, _ spec: AnimationSpec) {
        self.target = target
        if case let .spring(d, k, v) = spec { dampingRatio = d; stiffness = k; threshold = v ?? 0.001 }
        guard task == nil, state.value != target || velocity != 0 else { return }
        task = scope()?.launch { [weak self] in
            var last: Int64?
            _ = await withFrames { [weak self] now -> Bool? in
                guard let self else { return true }
                let dt = last.map { Float(min(now - $0, 33_333_333)) / 1e9 } ?? 1 / 120   // moves on its first frame too
                last = now
                guard self.step(dt) else { return nil }
                self.task = nil
                return true
            }
        }
    }

    @MainActor public func snap(to value: Float) {
        task?.cancel(); task = nil
        velocity = 0; target = value
        if state.value != value { state.value = value }
    }

    /// Advances the spring; true once it is at rest on its target.
    @MainActor private func step(_ dt: Float) -> Bool {
        var x = state.value - target, v = velocity
        let n = max(1, Int((dt / 0.002).rounded(.up))), h = dt / Float(n)
        let c = 2 * dampingRatio * stiffness.squareRoot()
        for _ in 0..<n { v += (-stiffness * x - c * v) * h; x += v * h }
        if abs(x) < threshold, abs(v) < threshold * stiffness.squareRoot() {
            velocity = 0; state.value = target
            return true
        }
        velocity = v; state.value = target + x
        return false
    }
}

/// UIKit's rule for controls inside a scroller: a quick swipe that starts on one scrolls, but once the finger has
/// been down for 150 ms the control keeps the touch until it lifts, wherever it goes (`delaysContentTouches`,
/// `touchesShouldCancel(in:)`).
/// On the pointer actor: anywhere else, each wait would hop threads and the handler would get its events late.
@PointerInputActor final class ControlHold {
    static let delayMillis: Int64 = 150
    private let scope: PointerInputScope
    private let claims: GestureClaim
    private let downTime: Int64
    private var elapsed: Int64 = 0
    /// The control owns the touch now.
    private(set) var held = false

    /// `claims`: what the control claims between gestures.
    init(_ scope: PointerInputScope, claims: GestureClaim, down: PointerInputChange) {
        self.scope = scope; self.claims = claims; downTime = down.uptimeMillis
    }

    /// The next event. `dragging`: the control already follows the finger.
    func next(_ g: AwaitPointerEventScope, pass: PointerEventPass = .Main, dragging: Bool = false) async throws -> PointerEvent {
        if !held, !dragging {
            let left = Self.delayMillis - elapsed
            if left > 0, let e = try await g.withTimeoutOrNull(left, { try await $0.awaitPointerEvent(pass) }) {
                if let c = e.changes.first { elapsed = max(elapsed, c.uptimeMillis - downTime) }
                return e
            }
            held = true
            scope.claimGestures(.drag)       // before the next move: a scroller's pan is decided synchronously
        }
        return try await g.awaitPointerEvent(pass)
    }

    /// Owns the touch from the start (a mouse on a Mac control: nothing else scrolls with a button held).
    func claim() { held = true; scope.claimGestures(.drag) }

    /// Call when the gesture ends, however it ends.
    func end() {
        scope.node.clearClaims()
        if !claims.isEmpty { scope.claimGestures(claims) }
    }

    enum Move { case wait, drag, scroll }
    /// What a move `d` away from the touch-down means before the control follows the finger. Few points are
    /// enough sideways, so the thumb leaves with the finger; up or down belongs to the scroller unless held.
    func decide(_ d: CGPoint, touchSlop: CGFloat) -> Move {
        let near = min(4, touchSlop)
        if abs(d.x) >= near, abs(d.x) >= abs(d.y) || held { return .drag }
        if held { return abs(d.y) >= near ? .drag : .wait }
        return abs(d.y) >= touchSlop ? .scroll : .wait
    }
}

/// Drives one liquid lens. The control moves its own resting place at once (1:1 with the finger, or to a tapped side)
/// and tells the lens by how much (`moveTarget`); `offset` is how far the lens still is from it. Called from pointer
/// handlers; `rect` and `offset` are read in the draw phase only: zero recompositions.
public final class LiquidLensState {
    public internal(set) var config: LiquidLensConfig
    let scope: TaskScope
    public let lift: Animatable<Float>
    private let lag = mutableStateOf(Float(0)), stretchState = mutableStateOf(Float(0))
    /// The lens' velocity (pt/s) and the stretch's (1/s).
    public private(set) var velocity: Float = 0
    private var stretchVelocity: Float = 0
    private var pull: CGFloat = 0
    private var stiffness: Float
    private var liftTask: Task<Void, Never>?
    private var motion: Task<Void, Never>?

    init(config: LiquidLensConfig, scope: TaskScope) {
        self.config = config
        self.scope = scope
        stiffness = config.followStiffness
        lift = Animatable(Float(0), converter: .float)
    }

    /// Relative change in length: > 0 longer and flatter, < 0 shorter and taller.
    public var stretch: Float { stretchState.value }
    /// Points between the resting place and the lens. Add it to the centre you draw.
    public var offset: CGFloat { CGFloat(lag.value) }

    /// Finger down: the lens lifts off the surface.
    @MainActor public func press() {
        liftTask?.cancel()
        liftTask = scope.launch { await self.lift.animateTo(1, animationSpec: self.config.pressInSpec) }
    }

    /// The resting place moved by `delta` points and the finger is `pastEnd` points (signed) beyond the end of the
    /// track. `flight`: a jump to a tapped place rather than a finger to follow.
    @MainActor public func moveTarget(by delta: CGFloat, pastEnd: CGFloat = 0, flight: Bool = false) {
        let newPull = config.overpull(for: pastEnd)
        // The pull is part of the offset the lens settles at.
        lag.value -= Float(delta)
        pull = newPull
        stiffness = flight ? config.flightStiffness : config.followStiffness
        run()
    }

    /// Finger up: the glass condenses into the solid thumb; the swing goes on by itself.
    @MainActor public func release() {
        liftTask?.cancel()
        liftTask = scope.launch { await self.lift.animateTo(0, animationSpec: self.config.releaseOutSpec) }
        if pull != 0 { pull = 0; run() }
    }

    /// A tap: the lens rises for the flight and condenses where it lands.
    @MainActor public func flash() {
        liftTask?.cancel()
        liftTask = scope.launch {
            let start = await withFrameNanos()
            _ = self.scope.launch { await self.lift.animateTo(1, animationSpec: self.config.pressInSpec) }
            while await withFrameNanos() - start < 130_000_000 { if Task.isCancelled { return } }
            guard !Task.isCancelled else { return }
            await self.lift.animateTo(0, animationSpec: self.config.releaseOutSpec)
        }
    }

    @MainActor private func run() {
        guard motion == nil else { return }
        motion = scope.launch { [weak self] in
            var last: Int64?
            _ = await withFrames { [weak self] now -> Bool? in
                guard let self else { return true }
                let dt = last.map { Float(min(now - $0, 33_333_333)) / 1e9 } ?? 1 / 120   // moves on its first frame too
                last = now
                guard self.step(dt) else { return nil }
                self.motion = nil
                return true
            }
        }
    }

    /// Advances both springs; true once everything is at rest.
    @MainActor private func step(_ dt: Float) -> Bool {
        let goal = Float(pull)
        var x = lag.value - goal, v = velocity, e = stretchState.value, ev = stretchVelocity
        let n = max(1, Int((dt / 0.002).rounded(.up))), h = dt / Float(n)
        let c = 2 * stiffness.squareRoot(), ec = 2 * config.stretchDamping * config.stretchStiffness.squareRoot()
        for _ in 0..<n {
            v += (-stiffness * x - c * v) * h
            x += v * h
            ev += (config.stretchStiffness * (config.stretch(for: v) - e) - ec * ev) * h
            e += ev * h
        }
        if abs(x) < 0.02, abs(v) < 1, abs(e) < 0.002, abs(ev) < 0.03 { x = 0; v = 0; e = 0; ev = 0 }
        velocity = v; stretchVelocity = ev
        lag.value = x + goal; stretchState.value = e
        return x == 0 && v == 0 && e == 0 && ev == 0
    }

    /// The lens at this frame around `center`, its resting place plus `offset`. Call it in the draw phase.
    public func rect(center: CGPoint, restSize: CGSize) -> CGRect {
        config.rect(center: CGPoint(x: center.x + offset, y: center.y), restSize: restSize,
                    lift: CGFloat(lift.asState.value), elongation: CGFloat(stretch))
    }
}

/// Which part of a lens to draw. A control with labels draws it in two: `.track` below them (only the track shrinks) and
/// `.edge` above them, so letters pass through the glass and bend at its rim. Without labels, `.whole` does both.
public enum LiquidLensPart { case whole, track, edge }

/// Compose's `remember { … }` for a lens state; the lens animates through the composition's frame clock.
public func rememberLiquidLens(_ config: LiquidLensConfig,
                               file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> LiquidLensState {
    let scope = rememberCoroutineScope(file: file, line: line, column: column)
    let state = remember(file: file, line: line, column: column) { LiquidLensState(config: config, scope: scope) }
    if state.config != config { state.config = config }     // a knob's growth and rim depend on its size
    return state
}

public extension DrawScope {
    /// Draws one liquid lens: soft contact shadow, the solid thumb (fading as it lifts) and, once lifted,
    /// the clear glass over the content beneath.
    func drawLiquidLens(state: LiquidLensState, center: CGPoint, restSize: CGSize,
                        solidColor: Color = .white, restShadow: Bool = false, tint: Color? = nil, dark: Bool, highContrast: Bool = false,
                        hidesSolidWhenLifted: Bool = true, glass: Bool = true) {
        let r = state.rect(center: center, restSize: restSize)
        let l = CGFloat(state.lift.asState.value)
        // Soft contact shadow while lifted; at rest the thumb lies flat on its track, as on iOS 26.
        let shadowLift = 2 + 6 * l
        for (spread, alpha) in [(shadowLift, Float(0.05)), (shadowLift * 2, Float(0.03))] where l > 0.01 {
            drawRoundRect(Color(0, 0, 0, alpha * Float(min(1, l))),
                          topLeft: CGPoint(x: r.minX - spread / 2, y: r.minY - spread / 2 + shadowLift * 0.4),
                          size: CGSize(width: r.width + spread, height: r.height + spread),
                          cornerRadius: (r.height + spread) / 2)
        }
        if restShadow, l < 0.995 {
            // UISlider's thumb: 14 % black, blurred 7.5 pt, 1 pt down (fitted to iOS 26.5), as one soft edge.
            drawSoftEdge(Color(0, 0, 0, 0.16 * Float(1 - max(0, l))), grow: -8, soft: 23.5, around: r.offsetBy(dx: 0, dy: 1))
        }
        let solidAlpha = hidesSolidWhenLifted ? Float(max(0, 1 - l)) : 1
        if solidAlpha > 0.005 {
            drawCapsule(solidColor.copy(alpha: solidColor.alpha * solidAlpha), topLeft: r.origin, size: r.size)
        }
        if glass { drawLiquidLensGlass(state: state, rect: r, tint: tint, dark: dark, highContrast: highContrast) }
    }

    /// Only the glass of a lens: clear (never blurred), the content inside at `contentScale`, and a thin
    /// bright rim that carries the color of whatever lies just inside it.
    func drawLiquidLensGlass(state: LiquidLensState, rect r: CGRect, part: LiquidLensPart = .whole, tint: Color? = nil,
                             dark: Bool, highContrast: Bool = false) {
        let l = state.lift.asState.value
        guard l > 0.005 else { return }
        // The content shrinks as the lens rises, so nothing jumps when it appears.
        let scale = part == .edge ? 1 : 1 + (state.config.contentScale - 1) * min(1, l)
        let edge = part != .track
        drawGlass(GlassSpec(rect: .zero, radii: SIMD4(repeating: Float(r.height / 2)), cornerStyle: 1,
                            // Sharp once lifted; frosted for the moment it condenses into the solid thumb.
                            blur: part == .edge ? 0 : CGFloat(max(0, 8 * l * (1 - l))),
                            refraction: edge ? state.config.rimReach * CGFloat(min(1, l)) : 0, bezel: min(r.height * 0.49, 9.5),
                            tint: edge ? tint ?? Color(1, 1, 1, state.config.veil) : .clear,
                            saturation: edge ? 1.1 : 1, highlight: edge ? state.config.rimLight * (dark ? 1 : 1.3) : 0, dispersion: state.config.dispersion, dark: dark,
                            alpha: min(1, l), highContrast: highContrast && edge ? 1 : 0,
                            contentScale: scale, rimWidth: 1.25),
                  topLeft: r.origin, size: r.size)
    }
}

// MARK: - Interactive glass (press scale, follow rubber-band, elevation bloom)

/// Tuning for `.glassEffect(interactive: true)`: press growth, finger-follow rubber band and the elevation
/// bloom (a quick tap barely lifts; holding blooms a deep shadow and stronger refraction).
/// Measured on a native `.glass()` button: it grows by about 16 pt whatever its size, lights up as a whole
/// (brightest under the finger) and stays raised however far outside the finger goes.
public struct InteractiveGlassConfig: Equatable {
    /// Points the longer side gains while pressed (at most 28%).
    public var pressGrowth: CGFloat = 16
    /// The furthest (points) the near edge reaches for a finger outside. In points, not a share of the size, so a wide
    /// button doesn't stretch out of its surroundings.
    public var maxReach: CGFloat = 6
    public var pressInSpec = AnimationSpec.spring(dampingRatio: 0.58, stiffness: 420, visibilityThreshold: 0.001)
    /// Release springs back with overshoot (underdamped).
    public var pressOutSpec = AnimationSpec.spring(dampingRatio: 0.58, stiffness: 420, visibilityThreshold: 0.001)
    /// Finger-follow rubber band: underdamped so moving the finger wiggles the platter.
    public var followSpec = AnimationSpec.spring(dampingRatio: 0.48, stiffness: 320, visibilityThreshold: 0.001)
    public var elevationDropSpec = AnimationSpec.spring(dampingRatio: 1.0, stiffness: 900, visibilityThreshold: 0.001)
    /// How the platter goes back to its size and place.
    public var settleSpec = AnimationSpec.spring(dampingRatio: 0.34, stiffness: 260, visibilityThreshold: 0.0005)

    public init(pressGrowth: CGFloat = 16, maxReach: CGFloat = 6) {
        self.pressGrowth = pressGrowth
        self.maxReach = maxReach
    }

    /// How far (points, signed) the platter reaches for a finger at `d` from its centre: mostly for what lies outside.
    public func reach(_ d: CGPoint, size: CGSize) -> CGPoint {
        func beyond(_ v: CGFloat, _ half: CGFloat) -> CGFloat {
            let out = max(0, abs(v) - half), pull = out + 0.25 * min(abs(v), half)
            return v < 0 ? -pull : pull
        }
        let x = beyond(d.x, size.width / 2), y = beyond(d.y, size.height / 2), l = hypot(x, y)
        guard l > 0.01 else { return .zero }
        let r = maxReach / (l + 40)
        return CGPoint(x: x * r, y: y * r)
    }

    /// Scale and shift of a platter: the near edge goes out by `reach`, the far edge and the sides come in by 0.4 of it.
    public func transform(size: CGSize, scale: CGFloat, reach r: CGPoint) -> (scaleX: CGFloat, scaleY: CGFloat, shift: CGPoint) {
        (scale + (0.6 * abs(r.x) - 0.8 * abs(r.y)) / max(size.width, 1),
         scale + (0.6 * abs(r.y) - 0.8 * abs(r.x)) / max(size.height, 1),
         CGPoint(x: 0.7 * r.x, y: 0.7 * r.y))
    }

    /// Scale of a pressed platter of `size`.
    public func pressScale(for size: CGSize) -> CGFloat { 1 + min(0.28, pressGrowth / max(size.width, size.height, 1)) }
}

/// Press/follow state for an interactive glass platter. Animated values are read only in the draw phase.
final class InteractiveGlassState {
    let config: InteractiveGlassConfig
    /// Observed only inside draw/pointer code (mutation policy off: never recomposes).
    let pressed = mutableStateOf(false)
    let touch = mutableStateOf(CGPoint(x: -1, y: -1), policy: neverEqualPolicy())
    let scale = Animatable(Float(1), converter: .float)
    /// Points the platter reaches toward the held finger.
    private(set) lazy var reachX = FollowSpring(scope: { [weak self] in self?.scope })
    private(set) lazy var reachY = FollowSpring(scope: { [weak self] in self?.scope })
    let elevation = Animatable(Float(0), converter: .float)
    /// Light intensity follows the press (whole-platter illumination + bright focal hotspot at finger).
    let pressAnim = Animatable(Float(0), converter: .float)
    var size = CGSize.zero
    weak var scope: TaskScope?
    private var scaleTask: Task<Void, Never>?
    private var lightTask: Task<Void, Never>?
    private var elevTask: Task<Void, Never>?

    init(config: InteractiveGlassConfig) { self.config = config }

    private func launch(_ work: @escaping @MainActor () async -> Void) -> Task<Void, Never>? {
        if let scope { return scope.launch(work) }
        return Task { @MainActor in await work() }
    }

    func press(_ at: CGPoint) {
        MainActor.assumeIsolated {
            pressed.value = true
            touch.value = at
            scaleTask?.cancel(); lightTask?.cancel(); elevTask?.cancel()
            scaleTask = launch { await self.scale.animateTo(Float(self.config.pressScale(for: self.size)), animationSpec: self.config.pressInSpec) }
            lightTask = launch { await self.pressAnim.animateTo(1, animationSpec: self.config.pressInSpec) }
            elevTask = launch {
                // Two-stage ramp: 0->0.15 in first 80ms, then blooms ->1.0 over next 200ms while held.
                await self.elevation.animateTo(0.15, animationSpec: tween(durationMillis: 80, easing: EaseOut))
                if self.pressed.value {
                    await self.elevation.animateTo(1, animationSpec: tween(durationMillis: 200, easing: EaseOut))
                }
            }
            updateFollow(at)
        }
    }

    func move(_ at: CGPoint) {
        MainActor.assumeIsolated {
            touch.value = at
            updateFollow(at)
        }
    }

    @MainActor private func updateFollow(_ at: CGPoint) {
        guard size.width > 0, size.height > 0 else { return }
        let r = config.reach(CGPoint(x: at.x - size.width / 2, y: at.y - size.height / 2), size: size)
        reachX.follow(Float(r.x), config.followSpec)
        reachY.follow(Float(r.y), config.followSpec)
    }

    // Read in the draw phase.
    private var transform: (scaleX: CGFloat, scaleY: CGFloat, shift: CGPoint) {
        config.transform(size: size, scale: CGFloat(scale.asState.value),
                         reach: CGPoint(x: CGFloat(reachX.value), y: CGFloat(reachY.value)))
    }
    func applyTransform(to g: inout GraphicsLayerScope) {
        let m = transform
        g.scaleX = m.scaleX; g.scaleY = m.scaleY
        g.translationX = m.shift.x; g.translationY = m.shift.y
    }
    func transformed(_ r: CGRect) -> CGRect {
        let m = transform, w = r.width * m.scaleX, h = r.height * m.scaleY
        return CGRect(x: r.midX + m.shift.x - w / 2, y: r.midY + m.shift.y - h / 2, width: w, height: h)
    }
    /// Adds the light of a held finger.
    func light(_ spec: inout GlassSpec) {
        let intensity = pressAnim.asState.value, t = touch.value
        guard intensity > 0.005 else { return }
        spec.lightPoint = SIMD2(t.x >= 0 ? Float(t.x / max(size.width, 1)) : 0.5, t.y >= 0 ? Float(t.y / max(size.height, 1)) : 0.5)
        spec.lightIntensity = intensity
    }

    func release() {
        MainActor.assumeIsolated {
            pressed.value = false
            scaleTask?.cancel(); lightTask?.cancel(); elevTask?.cancel()
            let jelloOut = config.settleSpec
            scaleTask = launch { await self.scale.animateTo(1, animationSpec: jelloOut) }
            lightTask = launch { await self.pressAnim.animateTo(0, animationSpec: self.config.pressOutSpec) }
            elevTask = launch { await self.elevation.animateTo(0, animationSpec: self.config.elevationDropSpec) }
            reachX.follow(0, jelloOut)
            reachY.follow(0, jelloOut)
        }
    }
}

/// Whether a glass control shows light or dark glass. iOS 26 decides by what lies behind it, not only by the appearance: in
/// light mode the glass turns dark over anything darker than a 30% gray, in dark mode it turns light over almost white,
/// and it stays put until the backdrop has changed clearly (black to mid gray keeps it dark).
final class GlassTone {
    /// Read in composition for the label's color; changes only when the glass switches.
    let isLight: MutableState<Bool>
    let amount: Animatable<Float>
    let probe = GlassProbe()
    private let scope: TaskScope
    private var darkMode: Bool
    private var measured = false
    /// A `.glassEffect` shape: it turns dark later than a button (below 20 % gray), and only while its short side is 64 pt at most.
    let isShape: Bool
    /// Others that go with this one: the shapes of a container that are drawn together.
    var followers: [GlassTone] = []
    static let largest: CGFloat = 64
    /// A button of the top bar: the scroll edge it stands on. Its glass has its own look (`GlassSpec.barLook`).
    let edge: ScrollEdgeTone?
    private(set) var luminance: Float = 1

    init(darkMode: Bool, isShape: Bool = false, edge: ScrollEdgeTone? = nil, scope: TaskScope) {
        self.darkMode = darkMode; self.isShape = isShape; self.edge = edge; self.scope = scope
        isLight = mutableStateOf(!darkMode)
        amount = Animatable(darkMode ? 0 : 1, converter: .float)
        probe.onLuminance = { [weak self] l in MainActor.assumeIsolated { self?.update(l) } }
    }

    /// Luminance at which light glass turns dark and dark glass turns light.
    static func thresholds(darkMode: Bool) -> (toDark: Float, toLight: Float) { darkMode ? (0.5, 0.7) : (0.0727, 0.25) }

    @MainActor func update(_ luminance: Float) {
        self.luminance = luminance
        // A bar button turns later than others: it is light over a gray of 30 % and dark under 20 %, also dimmed (iOS 26.5).
        var t = edge == nil ? Self.thresholds(darkMode: darkMode) : darkMode ? (toDark: 0.2, toLight: 0.25) : (toDark: 0.028, toLight: 0.045)
        if isShape, !darkMode { t.toDark = 0.0316 }
        // Reduce Transparency: hardly anything shows through, so the glass keeps to the appearance.
        let light = LiquidGlass.reduced.value ? !darkMode : isLight.value ? luminance >= t.toDark : luminance > t.toLight
        turn(light: light)
        for f in followers { f.turn(light: light) }
    }

    @MainActor private func turn(light: Bool) {
        let first = !measured
        measured = true
        guard light != isLight.value else { return }
        isLight.value = light
        let goal: Float = light ? 1 : 0
        if first { amount.snapTo(goal) } else { _ = scope.launch { await self.amount.animateTo(goal, animationSpec: .tween(durationMillis: 250)) } }
    }

    /// The appearance changed: start over from its own material.
    func appearance(darkMode dark: Bool) {
        guard dark != darkMode else { return }
        darkMode = dark; measured = false
        isLight.value = !dark
        MainActor.assumeIsolated { amount.snapTo(dark ? 0 : 1) }
    }

    /// Whether a shape of this size adapts. One that grew too large goes back to the appearance's glass.
    func adapts(to size: CGSize) -> Bool {
        if min(size.width, size.height) <= Self.largest + 0.01 { return true }
        measured = false
        if isLight.value == darkMode {
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.isLight.value = !self.darkMode
                MainActor.assumeIsolated { self.amount.snapTo(self.darkMode ? 0 : 1) }
            }
        }
        return false
    }

    var labelColor: Color { isLight.value ? Color(0, 0, 0) : Color(1, 1, 1) }
}

func rememberGlassTone(isShape: Bool = false, edge: ScrollEdgeTone? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> GlassTone {
    let dark = LocalColorScheme.current.isDark
    let scope = rememberCoroutineScope(file: file, line: line, column: column)
    let tone = remember(file: file, line: line, column: column) { GlassTone(darkMode: dark, isShape: isShape, edge: edge, scope: scope) }
    SideEffect { tone.appearance(darkMode: dark) }
    return tone
}

/// Marks a node whose content lies on glass that adapts.
private struct GlassInkElement: ModifierNodeElement {
    final class Node: ModifierNode {}
    let tone: GlassTone, active: Bool
    static func == (a: Self, b: Self) -> Bool { a.tone === b.tone && a.active == b.active }
    func create() -> Node { Node() }
    func update(_ node: Node) {}
}

extension Modifier {
    /// Not `active` (tinted, clear or no glass right now): the content keeps its place in the composition, and its colours.
    __consuming func glassInk(_ tone: GlassTone?, active: Bool) -> Modifier { tone.map { adding(GlassInkElement(tone: $0, active: active), kind: .glassInk) } ?? self }
    private var inkElement: GlassInkElement? {
        guard kinds.contains(.glassInk) else { return nil }
        for case .node(let n) in elements.reversed() { if let e = n.element(GlassInkElement.self) { return e } }
        return nil
    }
    var glassTone: GlassTone? { inkElement.flatMap { $0.active ? $0.tone : nil } }
    /// What a layout with this modifier holds: over glass that turned dark (or light), with the colours of that appearance.
    @inline(__always) func withGlassInk(_ content: () -> Void) {
        if let e = inkElement { GlassInk.provide(e.active ? e.tone : nil, content) } else { content() }
    }
}

extension GlassInk {
    static func provide(_ tone: GlassTone?, _ content: () -> Void) {
        let colors = LocalColorScheme.current, light = tone?.isLight.value ?? !colors.isDark, elevated = LocalUserInterfaceLevel.current == .elevated
        let other = remember(light, colors.isDark, elevated, colors.isHighContrast, [colors.tint.r, colors.tint.g, colors.tint.b, colors.tint.alpha]) { () -> ColorScheme? in
            guard light == colors.isDark else { return nil }
            let t = colors.tint
            return ColorScheme.resolve(UITraitCollection(userInterfaceStyle: light ? .light : .dark), elevated: elevated, highContrast: colors.isHighContrast,
                                       tint: t == colors.blue ? .systemBlue : UIColor(red: CGFloat(t.r), green: CGFloat(t.g), blue: CGFloat(t.b), alpha: CGFloat(t.alpha)))
        }
        let turned = other ?? colors
        CompositionLocalProvider(LocalColorScheme.provides(turned), LocalContentColor.provides(light == colors.isDark ? turned.label : LocalContentColor.current), content: content)
    }
}

extension GlassSpec {
    /// Bars in light mode: 251, 251, 255 over the grouped gray and 253 over white (SwiftUI, iOS 26.5).
    static let lightBarVeil = Color(0.991, 0.991, 1, 0.846)
    /// A top bar button's glass, fitted to SwiftUI's over white, grays, red, blue and black (iOS 26.5). `light`: 1 light
    /// glass, 0 dark. `level`: the scroll edge under it (`ScrollEdgeTone`). The glass sees past the edge's dimming.
    mutating func barLook(light: Float, level: Int, luminance: Float, glow: Float) {
        func mix(_ a: Color, _ b: Color, _ f: Float) -> Color {
            Color(a.r + (b.r - a.r) * f, a.g + (b.g - a.g) * f, a.b + (b.b - a.b) * f, a.alpha + (b.alpha - a.alpha) * f)
        }
        let lit: Color, unlit: Color
        if dark {
            // Over black there is nothing to dim: the plain bar glass.
            let dimmed = level == 1 && luminance > 0.006
            lit = Color(1, 1, 1, 0.8)
            unlit = dimmed ? Color(0.532, 0.532, 0.535, 0.35) : Color(0.158, 0.158, 0.16, 0.62)
            saturation = dimmed ? 2.08 : 1.35
        } else {
            let dimmed = level == 1
            lit = Color(1, 1, 1, dimmed ? 0.6 : 0.58)
            unlit = Color(0.16, 0.16, 0.16, 0.61)
            if dimmed { lift = 0.351; saturation = 1.45 }
        }
        rimLift = dark ? 0.21 : 0.12 + 0.83 * light
        var t = mix(unlit, lit, light)
        t = Color(min(1, t.r + 0.04 * glow), min(1, t.g + 0.04 * glow), min(1, t.b + 0.04 * glow), min(1, t.alpha + 0.05 * glow))
        tint = t
    }
    /// The wide, faint shadow of a light bar's glass, fitted to SwiftUI's.
    mutating func barShadow(_ strength: Float = 1) { shadow = 0.066 * strength; shadowRadius = 17; shadowOffset = 9 }
}

/// The interactive half of `.glassEffect(interactive: true)` (Extras.swift). Non-consuming pointer
/// observer: inner `.clickable` still fires; the platter reacts in the draw phase only.
func interactiveGlassModifier(_ base: Modifier, _ shape: Shape, tint: Color?, prominent: Bool, dark: Bool,
                              highContrast: Float, config: InteractiveGlassConfig = InteractiveGlassConfig(), glass: Glass? = nil,
                              tone: GlassTone? = nil, bar: Bool = false,
                              file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> Modifier {
    let base = base.focusShape(shape)
    let scope = rememberCoroutineScope(file: file, line: line, column: column)
    let state = remember(file: file, line: line, column: column) { InteractiveGlassState(config: config) }
    state.scope = scope
    // UIKit `.glass()` at rest (iOS 26.5): a hairline rim and a soft shadow around it, clear in light mode; in dark mode
    // a body that hardly shows on a dark card (28 becomes 26) and darkens a lighter one (116 becomes 80).
    let veil: Color
    if let glass {
        veil = glass.veil(dark: dark, large: tone != nil)
    } else if bar, dark, tint == nil {
        veil = Color(0.131, 0.131, 0.133, 0.75)       // toolbars and tab bars: 25 of 255 over black
    } else if bar, tint == nil {
        veil = GlassSpec.lightBarVeil
    } else if prominent {
        veil = tint ?? (dark ? Color(0.20, 0.20, 0.22, 0.45) : Color(1, 1, 1, 0.45))
    } else {
        veil = tint.map { $0.copy(alpha: 0.24) } ?? (dark ? Color(0.09, 0.09, 0.09, 0.386) : Color(1, 1, 1, 0.12))
    }
    // Buttons in a light bar have a wider, fainter shadow than others (fitted to SwiftUI, iOS 26.5).
    let barShadow = bar && !dark && tint == nil
    // On the glass of a partly open sheet a bar button is only a hint.
    let under = LocalSheet.current, sheet = bar && tint == nil ? under : nil
    func shown() -> Float { sheet.map { Float($0.solidity) } ?? 1 }
    let shadowColor = Color(0, 0, 0, 0.3)      // fitted beside SwiftUI's `.glass` button
    let glow: Float = dark && !prominent ? 0.04 : 0.14, thicken: Float = dark && !prominent ? 0.05 : 0.09
    return base.graphicsLayer { g in
        state.applyTransform(to: &g)
        let e = state.elevation.asState.value
        g.shape = shape
        g.shadowOutsideOnly = true
        g.shadowElevation = barShadow ? 0 : CGFloat(12 + 5 * e) * (under?.solidity ?? 1)
        g.spotShadowColor = shadowColor
        if !dark { g.ambientShadowColor = Color(0, 0, 0, 0.6) }
    }
    .drawBehind { s in
        state.size = s.size
        let e: Float = state.elevation.asState.value
        let intensity: Float = state.pressAnim.asState.value
        let short: CGFloat = min(s.size.width, s.size.height)
        // Clear glass bends more, as `Glass.spec` has it for the glass that doesn't react.
        let refraction: CGFloat = glass != nil ? GlassLook.bend(short)
            : min(12, short * 0.16) * CGFloat(0.35 + 0.95 * e)
        let bezel: CGFloat = glass.map { GlassLook.rounding(short, clear: $0.variant == .clear) } ?? min(14, short * 0.34)
        // A thin outline at rest. Pressed, the whole platter lights up and the outline only gets a little
        // thicker: UIKit's never turns into a bright ring.
        let rimHighlight: Float = (dark ? Float(0.20) : Float(0.16)) + 0.04 * intensity
        let on = shown(), veil = on < 1 ? lerp(SheetGlass.button(dark), veil, on) : veil
        let activeVeil = Color(min(1, veil.r + glow * intensity),
                               min(1, veil.g + glow * intensity),
                               min(1, veil.b + glow * intensity),
                               min(1, veil.alpha + thicken * intensity))
        let shape = s.resolved(shape)
        var spec = GlassSpec(rect: .zero, radii: shape.radii(for: s.size), cornerStyle: shape.cornerStyle,
                             blur: glass?.blurRadius ?? 1.2, refraction: refraction, bezel: bezel,
                             tint: activeVeil, saturation: glass != nil && glass?.tintColor == nil && tone != nil ? GlassLook.largeSaturation : 1.35, highlight: rimHighlight * on,
                             dispersion: 0, dark: dark, highContrast: highContrast,
                             rimWidth: 1 + 0.4 * e)
        spec.adaptsToSetting = glass?.variant != .clear
        spec.isBar = bar
        if barShadow { spec.barShadow((1 + 0.4 * e) * on) }
        if let tone, let edge = tone.edge {
            spec.probe = tone.probe
            spec.barLook(light: tone.amount.asState.value, level: edge.level.value, luminance: tone.luminance, glow: intensity)
        } else if let tone, !tone.isShape || tone.adapts(to: s.size) {
            spec.probe = tone.probe
            if glass?.tintColor == nil { spec.tone = tone.amount.asState.value; spec.tint = Color(1, 1, 1, (dark ? 0.05 : 0.09) * intensity) }
        }
        state.light(&spec)
        s.drawGlass(spec)
    }
    .glassTouch(state)
}

public extension DrawScope {
    /// iOS 26 Liquid Glass over whatever is drawn beneath (`glassEffect`): backdrop refraction, blur and rim.
    /// Falls back to a frosted fill where no backdrop can be read (inside an offscreen layer or a stencil clip).
    func drawGlass(_ spec: GlassSpec, topLeft: CGPoint = .zero, size: CGSize? = nil) {
        var g = LiquidGlass.apply(to: spec)
        g.rect = layerRect(topLeft, size ?? rest(topLeft))
        for i in g.more.indices { g.more[i].rect = layerRect(g.more[i].rect.origin, g.more[i].rect.size) }
        recorder.addGlass(g)
    }
}

extension Modifier {
    /// Follows the finger for an interactive glass shape, until it lifts or a scroller takes the touch. SwiftUI's glass gives it up
    /// at any time, buttons too, however long they were held (measured on iOS 26.5).
    __consuming func glassTouch(_ state: InteractiveGlassState) -> Modifier { pointerInput(Modifier.selfLitInput) { p in
        // Track the active touch continuously until ACTUAL finger lift (`!ch.pressed`), even if the finger
        // drags outside the button's bounds! Dragging past the edge keeps the button raised and stretches
        // it in the finger's direction instead of cancelling!
        p.claimGestures([.horizontal, .yieldsToScroll])      // sideways, a page that only scrolls up and down leaves it alone
        try await p.awaitEachGesture { scope in
            let down = try await scope.awaitFirstDown(requireUnconsumed: false)
            state.press(down.position)
            while true {
                let event = try await scope.awaitPointerEvent(.Initial)
                guard let ch = event.changes.first(where: { $0.id == down.id }) else {
                    state.release(); break
                }
                if !ch.pressed {
                    state.release(); break
                }
                if ch.position != ch.previousPosition {
                    state.move(ch.position)
                }
            }
        }
    } }
}

// MARK: - Glass morph (menu / popover / confirmation-dialog geometry morph)

/// Interpolates a popover's platter from its source rect (the anchor button) to its presented rect,
/// with corner radius, content alpha and source alpha driven by one progress spring.
public final class GlassMorphState {
    public let progress = Animatable(Float(0), converter: .float)
    /// Open: slightly underdamped (a soft landing); close: tighter and faster.
    public var openSpec = AnimationSpec.spring(dampingRatio: 0.75, stiffness: 320, visibilityThreshold: 0.001)
    public var closeSpec = AnimationSpec.spring(dampingRatio: 0.88, stiffness: 520, visibilityThreshold: 0.001)

    public var value: Float { progress.value }
    public var asState: MutableState<Float> { progress.asState }

    @MainActor public func open() { Task { await progress.animateTo(1, animationSpec: openSpec) } }
    @MainActor public func close() { Task { await progress.animateTo(0, animationSpec: closeSpec) } }
    @MainActor public func snapToOpen() { progress.snapTo(1) }
    @MainActor public func snapToClosed() { progress.snapTo(0) }

    /// Geometry at the current progress: the morphing rect and its corner radius, when the presented content
    /// fades in (late) and when the source anchor fades out (early).
    public func interpolatedRect(from source: CGRect, to target: CGRect, targetRadius: CGFloat = 24) -> (rect: CGRect, cornerRadius: CGFloat,
                                                                                                         contentAlpha: CGFloat, sourceAlpha: CGFloat) {
        let p = CGFloat(progress.asState.value)
        let rect = CGRect(x: source.minX + (target.minX - source.minX) * p,
                          y: source.minY + (target.minY - source.minY) * p,
                          width: source.width + (target.width - source.width) * p,
                          height: source.height + (target.height - source.height) * p)
        let r0 = min(source.width, source.height) / 2
        let cornerRadius = r0 + (targetRadius - r0) * p
        let contentAlpha = max(0, min(1, (p - 0.35) / 0.45))
        let sourceAlpha = max(0, min(1, 1 - (p - 0.05) / 0.30))
        return (rect, cornerRadius, contentAlpha, sourceAlpha)
    }
}

/// Compose's `remember { … }` for a glass morph state.
public func rememberGlassMorph(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> GlassMorphState {
    remember(file: file, line: line, column: column) { GlassMorphState() }
}
#endif
