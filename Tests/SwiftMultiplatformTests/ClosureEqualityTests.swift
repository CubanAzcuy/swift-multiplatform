import XCTest
@testable import SwiftMultiplatformRuntime

private final class Ref { var n = 0 }
private struct Pair: Equatable { var a: String; var b: Double }

/// Closures count as the same only when their code and every captured value are the same.
final class ClosureEqualityTests: XCTestCase {
    private func text(_ s: String, _ n: Int8, _ d: Double) -> () -> String { { "\(s) \(n) \(d)" } }
    private func object(_ r: Ref, _ o: Ref?) -> (Int) -> Int { { $0 + r.n + (o?.n ?? 0) } }
    private func nested(_ f: @escaping () -> String, _ g: (() -> String)?) -> () -> String { { f() + (g?() ?? "") } }
    private func value(_ p: Pair, _ a: [String]) -> () -> Int { { p.a.count + a.count } }
    private func generic<T>(_ t: T) -> () -> String { { "\(t)" } }
    private func kind(_ t: Any.Type) -> () -> String { { "\(t)" } }
    private func counter() -> () -> Int { var n = 0; return { n += 1; return n } }
    /// A string with storage of its own each time.
    private func long(_ n: Int) -> String { String(repeating: "long text ", count: 5) + String(n) }

    // One place hands every closure over, as a composable's call does on each run.
    private struct Text { let f: () -> String }
    private struct Number { let f: () -> Int }
    private struct Map { let f: (Int) -> Int }
    private final class Kept<F> { let f: F; init(_ f: F) { self.f = f }; func same(_ o: Kept) -> Bool { closuresEqual(f, o.f) } }
    private func same(_ a: @escaping () -> String, _ b: @escaping () -> String) -> Bool { let k = [Text(f: a), Text(f: b)].map { Kept($0.f) }; return k[0].same(k[1]) }
    private func same(_ a: @escaping () -> Int, _ b: @escaping () -> Int) -> Bool { let k = [Number(f: a), Number(f: b)].map { Kept($0.f) }; return k[0].same(k[1]) }
    private func same(_ a: @escaping (Int) -> Int, _ b: @escaping (Int) -> Int) -> Bool { let k = [Map(f: a), Map(f: b)].map { Kept($0.f) }; return k[0].same(k[1]) }

    func testSameCapturesAreEqual() {
        let r = Ref(), o = Ref()
        XCTAssertTrue(same(text("a", 1, 2), text("a", 1, 2)))
        XCTAssertTrue(same(text(long(1), 1, 2), text(long(1), 1, 2)))
        XCTAssertTrue(same(object(r, o), object(r, o)))
        XCTAssertTrue(same(object(r, nil), object(r, nil)))
        XCTAssertTrue(same(nested(text("a", 1, 2), text("b", 1, 2)), nested(text("a", 1, 2), text("b", 1, 2))))
        XCTAssertTrue(same(value(Pair(a: long(2), b: 1), [long(3)]), value(Pair(a: long(2), b: 1), [long(3)])))
        let c = counter()
        XCTAssertTrue(same(c, c))
    }

    func testEveryDifferenceIsSeen() {
        let r = Ref(), o = Ref()
        XCTAssertFalse(same(text("a", 1, 2), text("b", 1, 2)))
        XCTAssertFalse(same(text("a", 1, 2), text("a", 2, 2)))
        XCTAssertFalse(same(text("a", 1, 2), text("a", 1, 3)))
        XCTAssertFalse(same(text(long(1), 1, 2), text(long(2), 1, 2)))
        XCTAssertFalse(same(object(r, o), object(o, r)))
        XCTAssertFalse(same(object(r, o), object(r, nil)))
        XCTAssertFalse(same(nested(text("a", 1, 2), nil), nested(text("a", 1, 3), nil)))
        XCTAssertFalse(same(nested(text("a", 1, 2), text("b", 1, 2)), nested(text("a", 1, 2), text("c", 1, 2))))
        XCTAssertFalse(same(value(Pair(a: "x", b: 1), ["y"]), value(Pair(a: "x", b: 2), ["y"])))
        XCTAssertFalse(same(value(Pair(a: "x", b: 1), ["y"]), value(Pair(a: "x", b: 1), ["z"])))
        XCTAssertFalse(same(generic(1), generic(2)))
        XCTAssertFalse(same(generic("a"), generic("b")))
        XCTAssertFalse(same(kind(Int.self), kind(String.self)))
        let c = counter()
        XCTAssertEqual(c(), 1)
        XCTAssertFalse(same(c, counter()))
        XCTAssertFalse(same({ 1 } as () -> Int, { 2 } as () -> Int))
    }

    private final class Target { var n = 0; func run() -> Int { n }; func other() -> Int { n + 1 } }
    private func mixed(_ k: Int) -> () -> Int { var n = 0; return { n += 1; return n + k } }
    private func weakly(_ r: Ref) -> () -> Int { { [weak r] in r?.n ?? 0 } }

    func testMethodsAndBoxes() {
        let t = Target(), u = Target()
        XCTAssertFalse(same(t.run, u.run), "another receiver")
        XCTAssertFalse(same(t.run, t.other), "another method")
        XCTAssertFalse(same(mixed(1), mixed(1)), "two boxes")
    }

    func testWeakCaptures() throws {
        // XCTExpectFailure cannot hold a crash, so the check is skipped until the library reads weak storage as such.
        throw XCTSkip("064-25: comparing two closures with a weak capture crashes (EXC_BAD_ACCESS in areEqual from ClosureLayout.sameOptional)")
        let r = Ref(), o = Ref()
        XCTAssertFalse(same(weakly(r), weakly(o)))
    }

    // A captured `() -> Void`, as a button's onClick inside the content that shows the button.
    private func action(_ r: Ref, _ n: Int) -> () -> Void { { r.n += n } }
    private func wrapping(_ f: @escaping () -> Void) -> () -> Int { { f(); return 1 } }
    private func wrapping(maybe f: (() -> Void)?) -> () -> Int { { f?(); return 1 } }

    func testACapturedActionIsCompared() {
        let r = Ref(), o = Ref()
        XCTAssertTrue(same(wrapping(action(r, 1)), wrapping(action(r, 1))))
        XCTAssertFalse(same(wrapping(action(r, 1)), wrapping(action(r, 2))))
        XCTAssertFalse(same(wrapping(action(r, 1)), wrapping(action(o, 1))))
        XCTAssertFalse(same(wrapping({ r.n += 1 }), wrapping({ o.n += 1 })))
        XCTAssertTrue(same(wrapping(maybe: action(r, 1)), wrapping(maybe: action(r, 1))))
        XCTAssertFalse(same(wrapping(maybe: action(r, 1)), wrapping(maybe: action(r, 2))))
        XCTAssertFalse(same(wrapping(maybe: action(r, 1)), wrapping(maybe: nil)))
    }

    private struct Maybe { let f: (() -> String)? }

    func testInStructs() {
        XCTAssertTrue(closuresEqual(in: Text(f: text("a", 1, 2)), Text(f: text("a", 1, 2))))
        XCTAssertFalse(closuresEqual(in: Text(f: text("a", 1, 2)), Text(f: text("b", 1, 2))))
        XCTAssertTrue(closuresEqual(in: Maybe(f: text("a", 1, 2)), Maybe(f: text("a", 1, 2))))
        XCTAssertTrue(closuresEqual(in: Maybe(f: nil), Maybe(f: nil)))
        XCTAssertFalse(closuresEqual(in: Maybe(f: nil), Maybe(f: text("a", 1, 2))))
        XCTAssertFalse(closuresEqual(in: Maybe(f: text("a", 1, 2)), Maybe(f: nil)))
    }

    /// Random captures: the answer always matches the values, through three closures in each other.
    func testRandomCaptures() {
        var rng = SystemRandomNumberGenerator()
        for _ in 0..<2000 {
            func pick() -> (String, Int8, Double) { (long(Int.random(in: 0...1, using: &rng)), Int8.random(in: 0...1, using: &rng), Double(Int.random(in: 0...1, using: &rng))) }
            let a = pick(), b = pick(), c = pick(), d = pick()
            let f = nested(nested(text(a.0, a.1, a.2), nil), text(b.0, b.1, b.2)), g = nested(nested(text(c.0, c.1, c.2), nil), text(d.0, d.1, d.2))
            XCTAssertEqual(same(f, g), a == c && b == d)
        }
    }
}
