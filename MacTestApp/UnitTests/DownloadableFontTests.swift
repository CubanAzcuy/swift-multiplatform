#if os(Android)
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

@MainActor
final class DownloadableFontTests: XCTestCase {
    /// The provider may take many seconds for a first download: asked on the main thread, the app stands still for as long.
    /// This test holds the main thread, so only a request from another one can reach the provider meanwhile.
    func testTheProviderIsNotAskedOnTheMainThread() throws {
        let fonts = "dev.swiftmultiplatform.uitests.android.SlowFonts"
        let certificate = try XCTUnwrap(JavaObject.call(fonts, "certificate").string)
        _ = JavaObject.call(fonts, "forget")
        // As GoogleFontTypefaceLoader asks; nobody waits for the answer to this number.
        let fields = ["dev.swiftmultiplatform.uitests.fonts", "dev.swiftmultiplatform.uitests.android", "name=None&weight=700&italic=1&besteffort=true", "0", certificate, ""]
        XCTAssertEqual(androidString?("font:google:-7\t" + fields.joined(separator: "\t")), "1")
        var asked = ""
        for _ in 0..<40 where asked.isEmpty {
            _ = JavaObject.call("android.os.SystemClock", "sleep", .long(50))
            asked = JavaObject.call(fonts, "asked").string ?? ""
        }
        XCTAssertFalse(asked.isEmpty, "asked only once the main thread is free, so on it")
        XCTAssertNotEqual(asked, "main")
    }
}
#endif
