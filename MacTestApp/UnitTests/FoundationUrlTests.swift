#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import XCTest

/// SwiftMultiplatformFoundation's URL against what Apple's Foundation answers.
final class FoundationUrlTests: XCTestCase {
    func testAppendingPathExtension() throws {
        // With COMPOSE_FOUNDATION (the app has Foundation) URL is Foundation's own, which is not what is tested here.
        if !String(reflecting: SwiftMultiplatformFoundation.URL.self).hasPrefix("SwiftMultiplatformFoundation.") {
            throw XCTSkip("URL is Foundation's in this app")
        }
        for (address, e, wanted) in [("file:///a/b.tmp", "0", "file:///a/b.tmp.0"), ("file:///a/b", "0", "file:///a/b.0"), ("file:///a/b/", "0", "file:///a/b.0/"),
                                     ("https://x.org/p%20q?r=1", "jpg", "https://x.org/p%20q.jpg?r=1"), ("file:///a/b", "", "file:///a/b"),
                                     ("file:///a/b", "x y", "file:///a/b.x%20y"), ("https://x.org", "jpg", "https://x.org"), ("file:///a/b", "x/y", "file:///a/b")] {
            XCTAssertEqual(SwiftMultiplatformFoundation.URL(string: address)?.appendingPathExtension(e).absoluteString, wanted, "\(address) + \(e)")
        }
    }
}
#endif
