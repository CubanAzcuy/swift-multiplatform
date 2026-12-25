import XCTest
@testable import SwiftMultiplatform
import SwiftMultiplatformRuntime

/// The rest of the comparison with Compose 1.13.1: scrims compared as closures, a state observer's scopes keyed by callback, and more.
@MainActor final class CompareRestTests: XCTestCase {
    private final class Scope {}
    private final class Log { var lines: [String] = [] }

    private func scrim(_ n: Int) -> () -> Void { { _ = n } }

    func testScrimsAreComparedByWhatTheyCaptured() {
        let a = AdaptStrategy.Levitate(scrim: scrim(1))
        XCTAssertEqual(a, AdaptStrategy.Levitate(scrim: scrim(1)))
        XCTAssertNotEqual(a, AdaptStrategy.Levitate(scrim: scrim(2)))
        XCTAssertNotEqual(a, AdaptStrategy.Levitate())
        XCTAssertEqual(AdaptStrategy.Levitate(), AdaptStrategy.Levitate())
        let v = PaneAdaptedValue.levitated(alignment: .center, scrim: scrim(1))
        XCTAssertEqual(v, .levitated(alignment: .center, scrim: scrim(1)))
        XCTAssertNotEqual(v, .levitated(alignment: .center, scrim: scrim(2)))
        XCTAssertNotEqual(v, .levitated(alignment: .center, scrim: nil))
    }

    func testAScopeKeepsTheReadsOfEachCallback() {
        let a = mutableStateOf(0), b = mutableStateOf(0)
        let log = Log(), scope = Scope()
        let observer = SnapshotStateObserver { $0() }
        observer.start()
        defer { observer.stop() }
        func layout() { observer.observeReads(scope, onValueChangedForScope: { _ in log.lines.append("layout") }) { _ = a.value } }
        func draw() { observer.observeReads(scope, onValueChangedForScope: { _ in log.lines.append("draw") }) { _ = b.value } }
        layout(); draw()
        a.value = 1
        Snapshot.sendApplyNotifications()
        XCTAssertEqual(log.lines, ["layout"])
        b.value = 1
        Snapshot.sendApplyNotifications()
        XCTAssertEqual(log.lines, ["layout", "draw"])
        // The same callback again replaces its reads rather than adding to them.
        for _ in 0..<3 { layout() }
        a.value = 2
        Snapshot.sendApplyNotifications()
        XCTAssertEqual(log.lines, ["layout", "draw", "layout"])
        observer.clear(scope)
        a.value = 3; b.value = 3
        Snapshot.sendApplyNotifications()
        XCTAssertEqual(log.lines.count, 3)
    }

    func testAnnotationsComeInTheOrderAdded() {
        let text = buildAnnotatedString { b in
            b.addStringAnnotation(tag: "a", annotation: "1", start: 0, end: 0)
            b.withStyle(SpanStyle(fontWeight: .bold)) { $0.append("ab") }
            b.addStringAnnotation(tag: "b", annotation: "2", start: 1, end: 2)
        }
        func kinds(_ t: AnnotatedString) -> [String] { t.annotations.map { $0.item.base is SpanStyle ? "span" : $0.tag } }
        XCTAssertEqual(kinds(text), ["a", "span", "b"])
        XCTAssertEqual(kinds(AnnotatedString("ab", annotations: text.annotations)), ["a", "span", "b"])
        XCTAssertEqual(AnnotatedString("ab", annotations: text.annotations), text)
        XCTAssertEqual(kinds(text.subSequence(1, 2)), ["span", "b"])
        XCTAssertEqual(kinds(AnnotatedString("x") + text), ["a", "span", "b"])
        XCTAssertEqual(kinds(text.mapAnnotations { $0 }), ["a", "span", "b"])
    }
}
