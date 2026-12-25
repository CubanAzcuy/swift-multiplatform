#if canImport(UIKit)
import UIKit

/// Default color for Text (a CompositionLocal that tracks its readers, like LocalContentColor).
public let LocalContentColor = compositionLocalOf { Color.white }
#endif
