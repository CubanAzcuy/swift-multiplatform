#if canImport(UIKit)
import UIKit

/// Default color for Text (a static CompositionLocal, like LocalContentColor).
public let LocalContentColor = compositionLocalOf { Color.white }
#endif
