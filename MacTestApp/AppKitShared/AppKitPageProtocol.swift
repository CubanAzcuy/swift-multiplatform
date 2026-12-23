import Foundation
import CoreGraphics

/// What the Mac app (Catalyst) and the bundle with AppKit's controls know of each other.
@objc(MCAppKitPage) protocol AppKitPage: NSObjectProtocol {
    init()
    /// Shows `page` over `frame` (points of the window, from its top left corner); called again when either changes.
    func attach(page: String, frame: CGRect, dark: Bool)
    func detach()
}
