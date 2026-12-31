import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

#if os(Android) || os(Linux)
/// A kept picture can be sent to the graphics memory again before it is shown.
final class ImageBitmapPrepareTests: XCTestCase {
    func testPrepareAsksAndroid() async throws {
        let image = try XCTUnwrap(ImageBitmap(pixels: [0xFFFF0000, 0xFF00FF00], width: 2, height: 1)), real = AndroidBitmaps.prepare
        defer { AndroidBitmaps.prepare = real }
        nonisolated(unsafe) var asked: [Int32] = []
        AndroidBitmaps.prepare = { asked.append($0); real($0) }
        await image.prepareToDraw(); await image.prepareToDraw()
        XCTAssertEqual(asked, [image.id, image.id])
        var pixels: [UInt32] = []
        image.readPixels(&pixels)
        XCTAssertEqual(pixels, [0xFFFF0000, 0xFF00FF00], "still readable")
    }
}
#endif
