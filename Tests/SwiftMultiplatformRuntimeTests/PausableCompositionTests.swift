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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose runtime's PausableCompositionTests.kt.
// Compose's PausableComposition is a `Composition` here: it takes `setPausableContent` itself.
import XCTest
@testable import SwiftMultiplatformRuntime

final class PausableCompositionTests: CompositionTestCase {
    private var recording: [String] = []
    private var recorders = 0
    private func report(_ message: String) { if recorders > 0 { recording.append(message) } }
    private func report(_ message: String, _ block: () -> Void) {
        report("+\(message)")
        block()
        report("-\(message)")
    }
    private func record(_ block: () -> Void) -> String {
        let outer = recording
        recording = []
        recorders += 1
        block()
        recorders -= 1
        defer { recording = outer }
        return recording.joined(separator: ", ")
    }

    // MARK: the mock composables as Google's are: each restartable, and so is each content lambda

    private func PText(_ value: String) { Text(value) }        // Google's Text is @NonRestartableComposable
    private func PLinear(_ content: @escaping () -> Void) {
        Composable([content]) { Linear { Composable([content]) { content() } } }
    }
    private func A() {
        Composable {
            self.report("A") {
                self.report("^z")
                let z = remember { 0 }
                self.report("^Y")
                let y = remember { 1 }
                self.PText("A: \(z) \(y)")
                self.report("*B")
                self.B {
                    self.report("A:1") {
                        self.report("*C")
                        self.C()
                        self.report("*D")
                        self.D()
                    }
                }
            }
        }
    }
    private func B(_ content: @escaping () -> Void) {
        Composable([content]) {
            self.report("B") {
                self.report("*Linear")
                self.PLinear(content)
            }
        }
    }
    private func C() {
        Composable {
            self.report("C") {
                self.report("^x")
                let x = remember { 3 }
                self.report("*Text")
                self.PText("C: \(x)")
            }
        }
    }
    private func D() {
        Composable {
            self.report("D") {
                self.PLinear {
                    self.report("D:1") {
                        for _ in 0..<3 {
                            self.report("*C")
                            self.C()
                        }
                    }
                }
            }
        }
    }
    private func checkA(_ v: MockViewValidator) {
        v.Text("A: 0 1")
        v.Linear { v in
            v.Text("C: 3")
            v.Linear { v in for _ in 0..<3 { v.Text("C: 3") } }
        }
    }
    private func checkPausableContent(_ content: @escaping (MockViewValidator) -> Void) {
        validate { v in v.view("PausableContentHost") { $0.view("PausableContent", content) } }
    }

    // MARK: Google's workflow driver

    /// Google runs a workflow from a `LaunchedEffect`, after the composition that makes the pausable one; here the test runs it
    /// there itself.
    private final class Driver {
        let composition: Composition
        private let content: () -> Void
        private var host: View?
        private var contentView: View?
        private(set) var paused: PausedComposition?
        private(set) var iteration = 0
        var isComplete: Bool { host == nil || paused?.isComplete == true }

        init(_ composition: Composition, _ content: @escaping () -> Void, _ host: View, _ contentView: View) {
            self.composition = composition
            self.content = content
            self.host = host
            self.contentView = contentView
        }
        func setContent() {
            XCTAssertNil(paused)
            paused = composition.setPausableContent(content)
        }
        func setContentWithReuse() {
            XCTAssertNil(paused)
            paused = composition.setPausableContentWithReuse(content)
        }
        func resumeTillComplete(_ shouldPause: @escaping () -> Bool) {
            guard let paused else { return XCTFail("nothing paused") }
            while !paused.isComplete {
                paused.resume(shouldPause: shouldPause)
                iteration += 1
            }
        }
        func resumeOnce(_ shouldPause: @escaping () -> Bool) {
            guard let paused else { return XCTFail("nothing paused") }
            paused.resume(shouldPause: shouldPause)
        }
        func apply() {
            guard let paused, paused.isComplete else { return XCTFail("not complete") }
            paused.apply()
            self.paused = nil
            if let host, let contentView {
                host.addAt(host.children.count, contentView)
                self.host = nil
                self.contentView = nil
            }
        }
        func cancel() { paused?.cancel() }
        func reuseWorkflow() {
            setContentWithReuse()
            resumeTillComplete { true }
            apply()
        }
        func normalWorkflow() {
            setContent()
            resumeTillComplete { true }
            apply()
        }
    }

    private var drivers: [Driver] = []
    private var appliers: [ViewApplier] = []
    private var driver: Driver { drivers[0] }

    override func tearDown() {
        drivers = []
        appliers = []
        super.tearDown()
    }

    private func PausableContent(_ content: @escaping () -> Void) {
        let host = remember { View("PausableContentHost") }
        let contentView = remember { View("PausableContent") }
        ReusableComposeNode(factory: { host }, update: { _ in })
        let parent = rememberCompositionContext()
        let composition = remember(ObjectIdentifier(parent.live!)) { () -> Composition in
            let applier = ViewApplier(contentView)
            appliers.append(applier)
            return Composition(rootNode: contentView, applier: applier, parent: parent)
        }
        _ = remember { () -> Bool in
            drivers.append(Driver(composition, content, host, contentView))
            return true
        }
        DisposableEffect(0) { { composition.dispose() } }
    }

    private final class Logged: RememberObserver {
        let name: String
        let log: (String) -> Void
        init(_ name: String, _ log: @escaping (String) -> Void) { self.name = name; self.log = log }
        func onRemembered() { log("+\(name)") }
        func onForgotten() { log("-\(name)") }
        func onAbandoned() { log("!\(name)") }
    }

    /// Google's number of slices: Apple's are shorter (`Composer.shouldDeferBody`), so there are more of them.
    private func assertSlices(_ expected: Int, file: StaticString = #filePath, line: UInt = #line) {
        #if os(Android) || os(Linux) || os(WASI)
        XCTAssertEqual(expected, driver.iteration, file: file, line: line)
        #else
        // Apple runs one postponed body a slice: more slices than Google's.
        XCTAssertGreaterThan(driver.iteration, expected, file: file, line: line)
        #endif
    }

    // MARK: tests

    func testCanCreateARootPausableComposition() {
        let own = Recomposer()
        let pausable = Composition(rootNode: NSObject(), applier: NoOpApplier(), recomposer: own)
        pausable.dispose()
        own.cancel()
        own.close()
    }

    func testCanCreateANestedPausableComposition() {
        compose {
            let parent = rememberCompositionContext()
            DisposableEffect(0) {
                let pausable = Composition(rootNode: NSObject(), applier: NoOpApplier(), parent: parent)
                return { pausable.dispose() }
            }
        }
    }

    private let wholeRecording = "+A, ^z, ^Y, *B, +B, *Linear, +A:1, *C, +C, ^x, *Text, -C, *D, +D, +D:1, *C, +C, "
        + "^x, *Text, -C, *C, +C, ^x, *Text, -C, *C, +C, ^x, *Text, -C, -D:1, -D, -A:1, -B, -A"
    private let pausedRecording = "+A, ^z, ^Y, *B, -A, +B, *Linear, -B, +A:1, *C, *D, -A:1, +C, "
        + "^x, *Text, -C, +D, -D, +D:1, *C, *C, *C, -D:1, +C, ^x, *Text, -C, +C, ^x, *Text, -C, +C, ^x, *Text, -C"

    func testCanRecordAComposition() {
        let recorded = record {
            compose { self.A() }
            validate { self.checkA($0) }
        }
        XCTAssertEqual(wholeRecording, recorded)
    }

    func testCanPauseContent() {
        let recorded = record {
            compose { self.PausableContent { self.A() } }
            driver.normalWorkflow()
        }
        checkPausableContent { self.checkA($0) }
        assertSlices(9)
        XCTAssertEqual(pausedRecording, recorded)
    }

    func testCanPauseReusableContent() {
        let recorded = record {
            compose { self.PausableContent { self.A() } }
            driver.reuseWorkflow()
        }
        checkPausableContent { self.checkA($0) }
        assertSlices(9)
        XCTAssertEqual(pausedRecording, recorded)
    }

    func testCanPauseReusingContent() {
        compose { self.PausableContent { self.A() } }
        driver.setContentWithReuse()
        driver.resumeTillComplete { false }
        driver.apply()
        let recorded = record {
            driver.setContentWithReuse()
            driver.resumeTillComplete { true }
            driver.apply()
        }
        XCTAssertEqual(pausedRecording.components(separatedBy: ", "), recorded.components(separatedBy: ", "))
    }

    func testReuseFromRoot_preventsGroupIndexCollisionWithRootKey() {
        compose {
            let offset = 94
            self.PausableContent {
                for i in 0..<offset { key(i) {} }
                key(offset) { ReusableContent(offset) {} }
            }
        }
        for _ in 0..<2 {
            driver.setContentWithReuse()
            driver.resumeTillComplete { false }
            driver.apply()
        }
    }

    func testApplierOnlyCalledInApply() {
        compose { self.PausableContent { self.A() } }
        let applier = appliers[0]
        driver.setContent()
        XCTAssertEqual(0, applier.operations, "Applier was called during set content")
        driver.resumeTillComplete { false }
        XCTAssertEqual(0, applier.operations, "Applier was called during resume")
        driver.apply()
        XCTAssertGreaterThan(applier.operations, 0, "Applier wasn't called")
    }

    func testRememberOnlyCalledInApply() {
        var remembered = false
        let recorded = record {
            compose {
                self.PausableContent {
                    func object(_ name: String, line: UInt = #line) -> Logged {
                        remember(line: line) {
                            Logged(name) { event in
                                if event.hasPrefix("+") { remembered = true }
                                self.report(event)
                            }
                        }
                    }
                    let a = object("a")
                    self.report("C(\(a.name))")
                    self.B {
                        let b = object("b")
                        self.report("C(\(b.name))")
                        self.B {
                            let c = object("c")
                            self.report("C(\(c.name))")
                            self.C()
                            let d = object("d")
                            self.report("C(\(d.name))")
                            self.D()
                        }
                    }
                }
            }
            driver.setContent()
            XCTAssertFalse(remembered, "onRemember called during set content")
            driver.resumeTillComplete {
                XCTAssertFalse(remembered, "onRemember called during resume")
                return true
            }
            XCTAssertFalse(remembered, "onRemember called before resume returned")
            driver.apply()
            XCTAssertTrue(remembered, "onRemember was not called in apply")
        }
        XCTAssertEqual("C(a), +B, *Linear, -B, C(b), +B, *Linear, -B, C(c), C(d), +C, ^x, *Text, -C, +D, "
            + "-D, +D:1, *C, *C, *C, -D:1, +C, ^x, *Text, -C, +C, ^x, *Text, -C, +C, ^x, *Text, -C, +a, +b, +c, +d", recorded)
    }

    func testPausable_testRemember_RememberForgetOrder() {
        var entered: [String] = []
        compose {
            self.PausableContent {
                func used(_ name: String, line: UInt = #line, column: UInt = #column) {
                    _ = remember(line: line, column: column) { Logged(name) { if $0.hasPrefix("+") { entered.append(name) } } }
                }
                Composable {
                    used("L0B")
                    self.PLinear {
                        used("L1B")
                        self.PLinear {
                            used("L2B")
                            self.PLinear {
                                used("L3B")
                                self.PLinear { used("Leaf") }
                                used("L3A")
                            }
                            used("L2A")
                        }
                        used("L1A")
                    }
                    used("L0A")
                }
            }
        }
        driver.normalWorkflow()
        XCTAssertEqual(["L0B", "L1B", "L2B", "L3B", "Leaf", "L3A", "L2A", "L1A", "L0A"], entered, "Expected enter order")
    }

    private func reuseDeactivateOrder(times: Int) {
        let active = mutableStateOf(true), text = mutableStateOf("Value")
        compose { self.PausableContent { ReusableContentHost(active.value) { self.PText(text.value) } } }
        driver.setContent()
        driver.resumeTillComplete { true }
        for _ in 0..<times {
            active.value = false
            advance()
            driver.resumeTillComplete { true }
            active.value = true
            advance()
            driver.resumeTillComplete { true }
        }
        driver.apply()
        text.value = "Changed Value"
        advance()
        validate { v in v.view("PausableContentHost") { $0.view("PausableContent") { $0.Text("Changed Value") } } }
    }
    func testPausableComposition_reuseDeactivateOrder_100() { reuseDeactivateOrder(times: 100) }
    func testPausableComposition_reuseDeactivateOrder() { reuseDeactivateOrder(times: 1) }

    private struct TestError: Error {}
    private func pausable(_ block: (Composition) -> Void) {
        let own = Recomposer()
        let composition = Composition(rootNode: View("root"), applier: ViewApplier(View("root")), recomposer: own)
        defer {
            composition.dispose()
            own.cancel()
            own.close()
        }
        block(composition)
    }

    func testCancelRunsNoEffects() {
        var log: [String] = []
        pausable { composition in
            let handle = composition.setPausableContent {
                log.append("composed")
                SideEffect { log.append("side") }
                DisposableEffect(0) { log.append("start"); return { log.append("stop") } }
            }
            handle.resume { false }
            handle.cancel()
        }
        XCTAssertEqual(log, ["composed"])
    }

    /// Where Kotlin's content throws, a Swift composable reports the error.
    func testPausableComposition_throwInResume() {
        pausable { composition in
            let handle = composition.setPausableContent { reportCompositionError(TestError()) }
            handle.resume { false }
            XCTAssertTrue(composition.lastError is TestError)
            XCTAssertTrue(handle.isCancelled)
        }
    }

    func testPausableComposition_throwInResumeWithReuse_preservesOriginalException() {
        pausable { composition in
            let handle = composition.setPausableContentWithReuse { reportCompositionError(TestError()) }
            handle.resume { false }
            XCTAssertTrue(composition.lastError is TestError)
        }
    }

    func testPausableComposition_isAppliedReturnsCorrectValue() {
        pausable { composition in
            let handle = composition.setPausableContent { DisposableEffect(0) { {} } }
            XCTAssertFalse(handle.isApplied)
            handle.resume { false }
            XCTAssertFalse(handle.isApplied)
            handle.apply()
            XCTAssertTrue(handle.isApplied)
        }
    }

    func testPausableComposition_isCancelledReturnsCorrectValue() {
        pausable { composition in
            let handle = composition.setPausableContent { DisposableEffect(0) { {} } }
            XCTAssertFalse(handle.isCancelled)
            handle.resume { false }
            XCTAssertFalse(handle.isCancelled)
            handle.cancel()
            XCTAssertTrue(handle.isCancelled)
        }
    }

    func testRememberObserverCount() {
        var counts = [String: Int]()
        let observer = Logged("") { counts[$0, default: 0] += 1 }
        compose { self.PausableContent { _ = remember { observer } } }
        driver.setContent()
        driver.resumeTillComplete { false }
        driver.cancel()
        driver.composition.dispose()
        XCTAssertEqual(["!": 1], counts)
    }

    func testDeactivateAnotherComposition() {
        let state = mutableStateOf(false)
        var other: Composition?
        compose {
            self.PText("\(state.value)")
            let value = state.value
            SideEffect { if value { other?.deactivate() } }
            self.PausableContent { self.PText("\(state.value)") }
        }
        other = driver.composition
        driver.setContent()
        driver.resumeTillComplete { false }
        driver.apply()
        state.value = true
        Snapshot.sendApplyNotifications()
        advance()
        driver.setContent()
        driver.resumeTillComplete { false }
        driver.apply()
    }

    #if !os(WASI)   // wasm: waits on a DispatchGroup for a second thread
    /// Google marks the paused composition incomplete from the other thread; here a scope of it is invalidated there.
    func testMarkInvalidFromBackgroundThread() {
        var scope: RecomposeScope?
        compose {
            self.PausableContent {
                Composable {
                    scope = currentRecomposeScope
                    Text("Some composable")
                }
            }
        }
        driver.setContent()
        driver.resumeTillComplete { false }
        for _ in 0..<1000 {
            let done = DispatchGroup()
            let invalid = scope
            DispatchQueue.global().async(group: done) { for _ in 0..<10 { invalid?.invalidate() } }
            done.wait()
            driver.resumeTillComplete { false }
        }
        driver.apply()
        validate { v in v.view("PausableContentHost") { $0.view("PausableContent") { $0.Text("Some composable") } } }
    }
    #endif

    private func DefaultText(_ text: String, minLines: Int = 1, maxLines: Int = .max, color: Int) {
        Composable([text, minLines, maxLines, color]) {
            XCTAssertEqual(1, minLines)
            XCTAssertEqual(Int.max, maxLines)
            XCTAssertEqual(-1, color)
            Text(text)
        }
    }

    func testTryPausingTheSameScopeTwice() {
        var textComposed = false
        let text = mutableStateOf("blah")
        let color = compositionLocalOf { -1 }
        compose {
            self.PausableContent {
                textComposed = true
                self.DefaultText(text.value, color: color.current)
            }
        }
        driver.setContent()
        driver.resumeTillComplete { false }
        driver.apply()
        driver.composition.deactivate()
        driver.setContent()
        driver.resumeOnce { textComposed }
        text.value = "text"
        advance()
        driver.resumeOnce { true }
        driver.resumeTillComplete { false }
        driver.apply()
        validate { v in v.view("PausableContentHost") { $0.view("PausableContent") { $0.Text("text") } } }
    }

    #if !os(WASI)   // wasm: waits on a DispatchGroup for a second thread
    func testResumeOnBackgroundThread() {
        let text = mutableStateOf("Some text")
        func W(_ content: @escaping () -> Void) { PLinear(content) }
        // Fewer on Apple, where a slice that is always asked to pause runs one body: 1000 take minutes in a debug build.
        #if os(Android) || os(Linux) || os(WASI)
        let count = 1000
        #else
        let count = 100
        #endif
        compose {
            W { self.PText(text.value) }
            self.PausableContent { W { for _ in 0..<count { W { self.PText(text.value) } } } }
            W { self.PText(text.value) }
        }
        let writing = DispatchGroup()
        DispatchQueue.global().async(group: writing) { for n in 0..<100 { text.value = "Some text \(n)" } }
        driver.setContent()
        let resumed = DispatchGroup()
        DispatchQueue.global().async(group: resumed) { [driver] in
            while !driver.isComplete { driver.resumeOnce { true } }
        }
        resumed.wait()
        writing.wait()
        advance(ignorePendingWork: true)
        driver.resumeTillComplete { false }
        driver.apply()
        // An invalidation made off the main thread waits in its queue (Google's test lets its dispatcher run here).
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        advance()
        // What was written while the other threads composed has reached every text.
        validate { v in
            v.Linear { $0.Text("Some text 99") }
            v.view("PausableContentHost") { $0.view("PausableContent") { $0.Linear { v in
                for _ in 0..<count { v.Linear { $0.Text("Some text 99") } }
            } } }
            v.Linear { $0.Text("Some text 99") }
        }
    }
    #endif

    func testRememberObserverThrashing() {
        var events: [String] = []
        let enable = mutableStateOf(true), name = mutableStateOf("A")
        compose {
            self.PausableContent {
                if enable.value {
                    let key = name.value
                    _ = remember(key) {
                        Logged(key) { event in
                            let kind = ["+": "Remember", "-": "Forget", "!": "Abandon"][String(event.prefix(1))]!
                            events.append("\(kind)(\(event.dropFirst()))")
                        }
                    }
                }
            }
        }
        driver.setContent()
        driver.resumeTillComplete { false }
        for step in [{ enable.value = false }, { enable.value = true }, { name.value = "B" }, { enable.value = false },
                     { enable.value = true }] {
            step()
            advance()
            driver.resumeTillComplete { false }
        }
        driver.apply()
        XCTAssertEqual(4, events.count, "\(events)")
        XCTAssertEqual("Remember(B)", events.first)
        XCTAssertEqual(2, events.filter { $0 == "Abandon(A)" }.count)
        XCTAssertEqual(1, events.filter { $0 == "Abandon(B)" }.count)
    }

    func testPausableComposition_reusableContent() {
        let id = mutableStateOf(0)
        compose {
            self.PausableContent {
                Linear {
                    ReusableContent(id.value) {}
                    self.PText("After \(id.value)")
                }
            }
        }
        driver.setContent()
        driver.resumeTillComplete { false }
        driver.apply()
        driver.composition.deactivate()
        id.value += 1
        driver.setContentWithReuse()
        driver.resumeOnce { true }
        driver.resumeTillComplete { false }
        driver.apply()
    }
}

// Left out, as Swift cannot express them: pausableComposition_throwInApply and pausableComposition_diagnosticExceptionInApply
// (effects and node initialisers are not `throws`, and what would go wrong there is a trap Swift cannot catch),
// pausableComposition_throwIfReusedAfterCancel (the reuse of a disposed composition is a trap here; `testCancelAbandonsWhatWasComposed`
// of PausableSliceTests checks that cancelling disposes it).
