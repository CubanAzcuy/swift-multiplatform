import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
import SwiftMultiplatformRuntime
#if os(Android)
import Android
#endif

/// BasicText.android.kt's background text measurement: what decides it. The measuring itself is Android's.
@MainActor final class CompareBackgroundTextTests: XCTestCase {
    func testLengthLimits() {
        for (length, wanted) in [(0, false), (7, false), (8, true), (999, true), (1000, false), (5000, false)] {
            XCTAssertEqual(shouldPrefetch(length, apiLevel: 34, coreCount: 8), wanted, "length \(length)")
        }
    }

    func testAndroidVersionAndCores() {
        XCTAssertFalse(shouldPrefetch(100, apiLevel: 27, coreCount: 8))
        XCTAssertTrue(shouldPrefetch(100, apiLevel: 28, coreCount: 4))
        XCTAssertFalse(shouldPrefetch(100, apiLevel: 34, coreCount: 3))
    }

    func testOffByDefault() {
        XCTAssertNil(LocalBackgroundTextMeasurementExecutor.defaultValue)
    }

    #if os(Android)
    /// The executor is asked once for a text, again for another text or size, and not for another colour.
    func testTheExecutorIsAsked() throws {
        guard shouldPrefetch(100, apiLevel: Int(android_get_device_api_level()), coreCount: Int(sysconf(Int32(_SC_NPROCESSORS_CONF)))) else { throw XCTSkip("too few cores here") }
        var asked = 0
        let executor = TextMeasurementExecutor(try XCTUnwrap(JavaObject.listener("java.util.concurrent.Executor") { method, args in
            if method == "execute" { asked += 1; args.first?.object?.call("run") }
            return .null
        }))
        let text = mutableStateOf("eight or more characters"), color = mutableStateOf(Color.red), size = mutableStateOf(20.sp)
        try runComposeUiTest { t in
            try t.setContent {
                CompositionLocalProvider(LocalBackgroundTextMeasurementExecutor.provides(executor)) {
                    BasicText(text.value, style: TextStyle(color: color.value, fontSize: size.value))
                }
            }
            try t.waitForIdle()
            XCTAssertEqual(asked, 1)
            color.value = .blue; try t.waitForIdle()
            XCTAssertEqual(asked, 1, "a colour measures nothing")
            size.value = 24.sp; try t.waitForIdle()
            XCTAssertEqual(asked, 2)
            text.value = "another text of some length"; try t.waitForIdle()
            XCTAssertEqual(asked, 3)
            text.value = "short"; try t.waitForIdle()
            XCTAssertEqual(asked, 3, "too short to be worth it")
        }
    }
    #endif
}
