#if canImport(UIKit)
import UIKit

/// Canvas(modifier) { drawScope in ... }
public func Canvas(_ modifier: Modifier, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                   onDraw: @escaping (DrawScope) -> Void) {
    Spacer(modifier.drawBehind(file: file, line: line, column: column, onDraw), file: file, line: line, column: column)
}
#endif
