// Runs the tests that generate.py listed (Generated.swift), one for each call from TestActivity.java, and says in logcat
// (tag MCTEST) how each one went. There is no discovery without an Objective-C runtime, and XCTest is our own (xctest/).
#if os(Android)
import Android
#else
import Glibc
#endif
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformMaterial3

struct UiTest {
    let suite: String, name: String
    /// Why it is not in this build.
    var skip: String? = nil
    var run: (() throws -> Void)? = nil
    /// An async test, begun: the answer is asked again and again until it is true. Between the questions the main thread is Android's,
    /// so that what a test waits for can come from there.
    var begin: (() throws -> () throws -> Bool)? = nil
    var id: String { "\(suite).\(name)" }
}

func test<T: XCTestCase>(_ suite: String, _ name: String, _ body: @escaping @MainActor (T) throws -> Void) -> UiTest {
    UiTest(suite: suite, name: name, run: { try MainActor.assumeIsolated { let test = T(); try around(test) { try body(test) } } })
}

/// An async test: a task on the main queue, which is drained until the task is done.
func asyncTest<T: XCTestCase>(_ suite: String, _ name: String, _ body: @escaping @MainActor (T) async throws -> Void) -> UiTest {
    UiTest(suite: suite, name: name, run: {
        let test = T()
        try around(test) {
            var result: Result<Void, Error>?
            let task = Task { @MainActor in
                do { try await body(test); result = .success(()) } catch { result = .failure(error) }
            }
            let end = time(nil) + 30
            while result == nil, time(nil) < end { drain(nil); usleep(1000) }
            // Cancelled, so that it doesn't run on into the next test.
            guard let result else { task.cancel(); throw ComposeTestAssertionError("the async test did not end within 30 s") }
            try result.get()
        }
    }, begin: {
        let test = T()
        do { try setUp(test) } catch { tearDown(test); throw error }
        var result: Result<Void, Error>?
        let task = Task { @MainActor in
            do { try await body(test); result = .success(()) } catch { result = .failure(error) }
        }
        let end = time(nil) + 30
        return {
            if result == nil, time(nil) < end { return false }
            defer { tearDown(test) }
            guard let result else { task.cancel(); throw ComposeTestAssertionError("the async test did not end within 30 s") }
            try result.get()
            return true
        }
    })
}

/// XCTest's order around a test.
private func around(_ test: XCTestCase, _ body: () throws -> Void) throws {
    defer { tearDown(test) }
    try setUp(test)
    try body()
}
private func setUp(_ test: XCTestCase) throws { try test.setUpWithError(); test.setUp() }
private func tearDown(_ test: XCTestCase) {
    for block in test.teardownBlocks.reversed() { do { try block() } catch { XCTFail("teardown block threw \(error)") } }
    test.tearDown()
    do { try test.tearDownWithError() } catch { XCTFail("tearDownWithError threw \(error)") }
}

func skipped(_ suite: String, _ name: String, _ why: String) -> UiTest { UiTest(suite: suite, name: name, skip: why) }

@_silgen_name("_dispatch_main_queue_callback_4CF") private func drain(_ msg: UnsafeMutableRawPointer?)
#if os(Android)
@_silgen_name("__android_log_write") @discardableResult private func logWrite(_ priority: Int32, _ tag: UnsafePointer<CChar>, _ text: UnsafePointer<CChar>) -> Int32

private func say(_ line: String) { logWrite(4, "MCTEST", String(line.split(separator: "\n", omittingEmptySubsequences: false).joined(separator: " | ").prefix(1500))) }

nonisolated(unsafe) private var queue: [UiTest] = []
nonisolated(unsafe) private var next = 0, passed = 0, failed = 0, skips = 0

@_cdecl("compose_main")
public func composeMain() {
    ComposeApp.setContent {}
}

private func string(_ e: JNIEnvironment, _ s: jstring) -> String {
    let c = e.pointee!.pointee.GetStringUTFChars!(e, s, nil)!
    defer { e.pointee!.pointee.ReleaseStringUTFChars!(e, s, c) }
    return String(cString: c)
}

@_cdecl("Java_dev_swiftmultiplatform_uitests_android_TestActivity_plan")
public func plan(_ e: JNIEnvironment, _ activity: jobject, _ filter: jstring, _ after: jstring) {
    let wanted = string(e, filter).split(separator: ",").map(String.init)
    queue = allUiTests.filter { t in wanted.isEmpty || wanted.contains(t.suite) || wanted.contains(t.id) }
    let selected = queue.count
    let after = string(e, after)
    if !after.isEmpty, let i = queue.firstIndex(where: { $0.id == after }) { queue.removeFirst(i + 1) }
    next = 0; passed = 0; failed = 0; skips = 0
    say("MCTEST PLAN bundle=\(allUiTests.count) selected=\(selected) now=\(queue.count)")
}

/// The async test that runs, and when it began.
nonisolated(unsafe) private var running: (test: UiTest, isDone: () throws -> Bool, start: timespec)?

/// 0: there is none left, or the time is up; 1: one ended; 2: an async one still runs.
@_cdecl("Java_dev_swiftmultiplatform_uitests_android_TestActivity_runNext")
public func runNext(_ e: JNIEnvironment, _ activity: jobject, _ time: jboolean) -> jint {
    if let (t, isDone, start) = running {
        do { if try !isDone() { return 2 }; ended(t, start, nil) } catch { ended(t, start, error) }
        running = nil
        return 1
    }
    guard next < queue.count else { say("MCTEST DONE passed=\(passed) failed=\(failed) skipped=\(skips)"); return 0 }
    guard time != 0 else { say("MCTEST PAUSE"); return 0 }
    let t = queue[next]
    next += 1
    if let why = t.skip {
        skips += 1
        say("MCTEST SKIP \(t.id) \(why)")
        return 1
    }
    say("MCTEST RUN \(t.id)")
    host(e, activity)
    XCTestFailures = []
    var start = timespec()
    clock_gettime(CLOCK_MONOTONIC, &start)
    do {
        if let begin = t.begin { running = (t, try begin(), start); return 2 }
        try t.run!()
        ended(t, start, nil)
    } catch { ended(t, start, error) }
    return 1
}
private func ended(_ t: UiTest, _ start: timespec, _ error: Error?) {
    var end = timespec()
    clock_gettime(CLOCK_MONOTONIC, &end)
    let ms = (end.tv_sec - start.tv_sec) * 1000 + (end.tv_nsec - start.tv_nsec) / 1_000_000, skip = error as? XCTSkip
    if let error, skip == nil { XCTestFailures.append("threw \(error)") }
    ComposeUiTest.makeHost = nil
    ComposeUiTest.removeHost = nil
    if !XCTestFailures.isEmpty {
        failed += 1
        for m in XCTestFailures.prefix(8) { say("MCTEST WHY \(t.id) \(m)") }
        say("MCTEST FAIL \(t.id) \(ms)ms")
    } else if let skip {
        skips += 1
        say("MCTEST SKIP \(t.id) XCTSkip \(skip.message)")
    } else {
        passed += 1
        say("MCTEST PASS \(t.id) \(ms)ms")
    }
}

/// ui-test's host is a real ComposeView in the activity, made by Kotlin for the size and content of each test.
private func host(_ e: JNIEnvironment, _ activity: jobject) {
    let jni = e.pointee!.pointee
    let cls = jni.GetObjectClass!(e, activity)!
    let method = jni.GetStaticMethodID!(e, cls, "makeHost", "(FF)I")!
    // Android goes on laying out and drawing what is in its window, also while the rest of an async test runs.
    let remove = jni.GetStaticMethodID!(e, cls, "removeHost", "()V")!
    ComposeUiTest.removeHost = { e.pointee!.pointee.CallStaticVoidMethodA!(e, cls, remove, []) }
    ComposeUiTest.makeHost = { size, page in
        ComposeApp.setContent("uitest", page)
        let jni = e.pointee!.pointee
        let number = jni.CallStaticIntMethodA!(e, cls, method, [jvalue(f: Float(size.width)), jvalue(f: Float(size.height))])
        return ComposeView.all[number]!
    }
}
#endif
