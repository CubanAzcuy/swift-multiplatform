import XCTest
@testable import SwiftMultiplatformRuntime

/// Keeps the key each composable's group was started with, by the function's name.
private final class Keys: CompositionTracer {
    var byName: [String: Int] = [:]
    func traceEventStart(key: Int, info: String) { byName[String(info.prefix { $0 != " " })] = key }
    func traceEventEnd() {}
}

@Composable private func KeyedPlain() {}
@Composable private func KeyedParameters(title: String, count: Int) {}
@Composable private func KeyedGeneric<T>(value: T) where T: Equatable {}
private struct KeyedOwner { @Composable func KeyedMember(on: Bool) {} }

/// The `@Composable` macro writes the key so that it compiles where `Int` has 32 bits. With 64 bits the compiled
/// program has the same number as before: these are what the macro wrote as plain literals.
final class ComposableKeyValueTests: XCTestCase {
    func testCompiledKeysAreUnchanged() {
        let keys = Keys()
        Composer.tracer = keys
        defer { Composer.tracer = nil }
        let root = TNode("root")
        let recomposer = Recomposer()
        let composition = Composition(rootNode: root, applier: TApplier(root), recomposer: recomposer)
        composition.setContent {
            KeyedPlain()
            KeyedParameters(title: "a", count: 1)
            KeyedGeneric(value: 2)
            KeyedOwner().KeyedMember(on: true)
        }
        composition.dispose()
        let expected: [String: Int64] = [
            "KeyedPlain": 53_348_291_134_211_574, "KeyedParameters": 448_493_901_572_427_271,
            "KeyedGeneric": 619_615_238_752_322_505, "KeyedMember": 1_030_699_245_075_068_686,
        ]
        for (name, key) in expected {
            XCTAssertEqual(keys.byName[name], Int(truncatingIfNeeded: key), "\(name): \(keys.byName[name].map(String.init) ?? "not traced")")
        }
    }
}
