import XCTest

/// Touches at exact times, played as one gesture. XCUICoordinate waits for the app to come to rest between gestures, so it
/// can't touch a list that is still moving. Uses XCTest's own event record (private; UI tests only).
struct TouchSequence {
    /// One finger: its points, and the seconds from the start at which it is there. Lifts at the last one.
    var fingers: [[(at: TimeInterval, to: CGPoint)]] = []

    /// A flick from `from` by `dy` over `seconds`, in 60 Hz steps.
    mutating func flick(from: CGPoint, dy: CGFloat, seconds: TimeInterval, at t: TimeInterval) {
        let n = max(2, Int(seconds * 60))
        fingers.append((0...n).map { i in (t + seconds * Double(i) / Double(n), CGPoint(x: from.x, y: from.y + dy * CGFloat(i) / CGFloat(n))) })
    }
    /// One finger moving by each of `steps` (points), one per 1/60 s; it lifts at the last one.
    mutating func path(from: CGPoint, steps: [CGFloat]) {
        var y = from.y, f: [(at: TimeInterval, to: CGPoint)] = [(0, from)]
        for (i, d) in steps.enumerated() { y += d; f.append((Double(i + 1) / 60, CGPoint(x: from.x, y: y))) }
        fingers.append(f)
    }
    mutating func hold(_ p: CGPoint, at t: TimeInterval, seconds: TimeInterval) { fingers.append([(t, p), (t + seconds, p)]) }

    func play() throws {
        typealias InitTouch = @convention(c) (AnyObject, Selector, CGPoint, Double) -> Unmanaged<AnyObject>
        typealias Move = @convention(c) (AnyObject, Selector, CGPoint, Double) -> Void
        typealias Lift = @convention(c) (AnyObject, Selector, Double) -> Void
        typealias InitRecord = @convention(c) (AnyObject, Selector, NSString, Int) -> Unmanaged<AnyObject>
        typealias Play = @convention(c) (AnyObject, Selector, UnsafeMutablePointer<NSError?>?) -> Bool
        // An error, not a skip: a skip would read like "not asked for".
        func missing(_ name: String) -> NSError { NSError(domain: "TouchSequence", code: 2, userInfo: [NSLocalizedDescriptionKey: "XCTest has no \(name)"]) }
        func call<T>(_ o: AnyObject, _ name: String, _: T.Type) throws -> (T, Selector) {
            let s = NSSelectorFromString(name)
            guard o.responds(to: s), let m = class_getMethodImplementation(object_getClass(o), s) else { throw missing(name) }
            return (unsafeBitCast(m, to: T.self), s)
        }
        func alloc(_ name: String) throws -> AnyObject {
            guard let c = NSClassFromString(name) as? NSObject.Type,
                  let o = (c as AnyObject).perform(NSSelectorFromString("alloc"))?.takeUnretainedValue() else { throw missing(name) }
            return o
        }
        let empty = try alloc("XCSynthesizedEventRecord")
        let (make, makeS) = try call(empty, "initWithName:interfaceOrientation:", InitRecord.self)
        let record = make(empty, makeS, "touches", 1).takeUnretainedValue()
        for f in fingers {
            let blank = try alloc("XCPointerEventPath")
            let (down, downS) = try call(blank, "initForTouchAtPoint:offset:", InitTouch.self)
            let path = down(blank, downS, f[0].to, f[0].at).takeUnretainedValue()
            let (move, moveS) = try call(path, "moveToPoint:atOffset:", Move.self)
            for p in f.dropFirst() { move(path, moveS, p.to, p.at) }
            let (lift, liftS) = try call(path, "liftUpAtOffset:", Lift.self)
            lift(path, liftS, f.last!.at)
            let add = NSSelectorFromString("addPointerEventPath:")
            guard record.responds(to: add) else { throw missing("addPointerEventPath:") }
            _ = record.perform(add, with: path)
        }
        let (go, goS) = try call(record, "synthesizeWithError:", Play.self)
        var error: NSError?
        if !go(record, goS, &error) { throw error ?? NSError(domain: "TouchSequence", code: 1) }
    }
}
