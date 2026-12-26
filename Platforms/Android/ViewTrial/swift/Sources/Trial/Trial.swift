import Android

// The trial scene. Swift decides what exists, where it is and what order it draws in; Kotlin replays the buffer.
// All values are 32-bit words; floats are stored as their bits. Coordinates are pixels.

enum Op {
    static let props: Int32 = 1      // id, x, y, w, h, translationY, alpha, rotation, clipRadius (< 0 = no clip)
    static let record: Int32 = 2     // id, word count, commands; children come before their parents
    static let viewFrame: Int32 = 3  // view, x, y, w, h in root pixels, for touch and accessibility
    static let rect: Int32 = 10      // l, t, r, b, colour
    static let node: Int32 = 11      // id
    static let view: Int32 = 12      // view, x, y
}

enum NodeID { static let root: Int32 = 1, button: Int32 = 3, rotated: Int32 = 5, list: Int32 = 6, content: Int32 = 7 }
enum ViewID { static let glass: Int32 = 100, field: Int32 = 101, rotated: Int32 = 102, web: Int32 = 103, plain: Int32 = 104 }

struct Box {
    var x: Float, y: Float, w: Float, h: Float
    func contains(_ px: Float, _ py: Float) -> Bool { px >= x && py >= y && px < x + w && py < y + h }
}

enum Scene {
    static let glass = Box(x: 200, y: 350, w: 200, h: 100)
    static let field = Box(x: 100, y: 600, w: 800, h: 150)
    static let button = Box(x: 600, y: 630, w: 350, h: 80)
    static let rotated = Box(x: 390, y: 900, w: 300, h: 300)
    static let list = Box(x: 100, y: 1350, w: 880, h: 700)
    // Inside the list's content.
    static let plain = Box(x: 0, y: 440, w: 300, h: 200)
    static let web = Box(x: 320, y: 440, w: 560, h: 500)
}

struct FrameWriter {
    let words: UnsafeMutableBufferPointer<Int32>
    private(set) var count = 0

    init(_ words: UnsafeMutableBufferPointer<Int32>) { self.words = words }

    mutating func put(_ v: Int32) {
        precondition(count < words.count, "frame buffer is full")
        words[count] = v
        count += 1
    }
    mutating func put(_ v: Float) { put(Int32(bitPattern: v.bitPattern)) }

    mutating func props(_ id: Int32, _ b: Box, translationY: Float = 0, alpha: Float = 1, rotation: Float = 0, clip: Float = -1) {
        put(Op.props); put(id); put(b.x); put(b.y); put(b.w); put(b.h)
        put(translationY); put(alpha); put(rotation); put(clip)
    }
    mutating func record(_ id: Int32, _ body: (inout FrameWriter) -> Void) {
        put(Op.record); put(id)
        let at = count
        put(Int32(0))
        body(&self)
        words[at] = Int32(count - at - 1)
    }
    mutating func rect(_ b: Box, _ argb: UInt32) {
        put(Op.rect); put(b.x); put(b.y); put(b.x + b.w); put(b.y + b.h); put(Int32(bitPattern: argb))
    }
    mutating func node(_ id: Int32) { put(Op.node); put(id) }
    mutating func view(_ id: Int32, _ x: Float, _ y: Float) { put(Op.view); put(id); put(x); put(y) }
    mutating func viewFrame(_ id: Int32, _ b: Box) { put(Op.viewFrame); put(id); put(b.x); put(b.y); put(b.w); put(b.h) }
}

func write(_ f: inout FrameWriter, width: Float, height: Float, scroll: Float, full: Bool) {
    let content = Box(x: 0, y: 0, w: Scene.list.w, h: 3000)
    if full {
        f.viewFrame(ViewID.glass, Scene.glass)
        f.viewFrame(ViewID.field, Scene.field)
        f.viewFrame(ViewID.rotated, Scene.rotated)
    }
    for (id, b) in [(ViewID.plain, Scene.plain), (ViewID.web, Scene.web)] {
        f.viewFrame(id, Box(x: Scene.list.x + b.x, y: Scene.list.y + b.y - scroll, w: b.w, h: b.h))
    }
    // Scrolling is only this property: nothing is recorded again.
    f.props(NodeID.content, content, translationY: -scroll)
    guard full else { return }

    f.record(NodeID.content) {
        $0.rect(Box(x: 0, y: 400, w: 880, h: 40), 0xFFFF_8000)      // marker that touches both native views
        $0.view(ViewID.plain, Scene.plain.x, Scene.plain.y)
        $0.view(ViewID.web, Scene.web.x, Scene.web.y)
    }
    f.props(NodeID.list, Scene.list, clip: 0)
    f.record(NodeID.list) { $0.node(NodeID.content) }

    f.props(NodeID.rotated, Scene.rotated, alpha: 0.5, rotation: 45, clip: 40)
    f.record(NodeID.rotated) { $0.view(ViewID.rotated, 0, 0) }

    f.props(NodeID.button, Scene.button)
    f.record(NodeID.button) { $0.rect(Box(x: 0, y: 0, w: Scene.button.w, h: Scene.button.h), 0xFFFF_0000) }

    f.props(NodeID.root, Box(x: 0, y: 0, w: width, h: height))
    f.record(NodeID.root) {
        $0.rect(Box(x: 0, y: 0, w: width, h: height), 0xFFFF_FFFF)
        $0.rect(Box(x: 100, y: 300, w: 400, h: 200), 0xFF00_00FF)
        $0.view(ViewID.glass, Scene.glass.x, Scene.glass.y)         // see-through native view over our blue
        $0.view(ViewID.field, Scene.field.x, Scene.field.y)
        $0.node(NodeID.button)                                      // ours, above the native text field
        $0.node(NodeID.rotated)
        $0.node(NodeID.list)
    }
}

/// Topmost first, the reverse of the drawing order.
func hitTest(_ x: Float, _ y: Float, scroll: Float) -> Int32 {
    if Scene.list.contains(x, y) {
        let cx = x - Scene.list.x, cy = y - Scene.list.y + scroll
        if Scene.web.contains(cx, cy) { return ViewID.web }
        if Scene.plain.contains(cx, cy) { return ViewID.plain }
        return NodeID.list
    }
    // Turned by 45 degrees: the point turned back, about its middle.
    let dx = x - (Scene.rotated.x + Scene.rotated.w / 2), dy = y - (Scene.rotated.y + Scene.rotated.h / 2), k = Float(0.70710678)
    if abs((dx + dy) * k) < Scene.rotated.w / 2 && abs((dy - dx) * k) < Scene.rotated.h / 2 { return ViewID.rotated }
    if Scene.button.contains(x, y) { return NodeID.button }
    if Scene.field.contains(x, y) { return ViewID.field }
    if Scene.glass.contains(x, y) { return ViewID.glass }
    return 0
}

@_cdecl("Java_dev_swiftcompose_trial_Native_frame")
public func nativeFrame(_ env: UnsafeMutablePointer<JNIEnv?>, _ cls: jclass, _ buffer: jobject,
                        _ width: jfloat, _ height: jfloat, _ scroll: jfloat, _ full: jboolean) -> jint {
    let jni = env.pointee!.pointee
    guard let address = jni.GetDirectBufferAddress!(env, buffer) else { return -1 }
    let words = Int(jni.GetDirectBufferCapacity!(env, buffer)) / 4
    let base = address.bindMemory(to: Int32.self, capacity: words)
    var f = FrameWriter(UnsafeMutableBufferPointer(start: base, count: words))
    write(&f, width: width, height: height, scroll: scroll, full: full != 0)
    return jint(f.count)
}

@_cdecl("Java_dev_swiftcompose_trial_Native_hitTest")
public func nativeHitTest(_ env: UnsafeMutablePointer<JNIEnv?>, _ cls: jclass, _ x: jfloat, _ y: jfloat, _ scroll: jfloat) -> jint {
    hitTest(x, y, scroll: scroll)
}
