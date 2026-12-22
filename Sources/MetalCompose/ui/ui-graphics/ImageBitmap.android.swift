#if os(Android)
import ComposeFoundation
/// Images are left out of this trial: only the type exists.
public enum ImageBitmapConfig: Equatable { case argb8888, alpha8, rgb565, f16, gpu }
public final class ImageBitmap: Hashable, @unchecked Sendable {
    public let width: Int, height: Int
    public var density: CGFloat = 1
    public init?(width: Int, height: Int) { self.width = width; self.height = height }
    public static func == (a: ImageBitmap, b: ImageBitmap) -> Bool { a === b }
    public func hash(into h: inout Hasher) { h.combine(ObjectIdentifier(self)) }
}
#endif
