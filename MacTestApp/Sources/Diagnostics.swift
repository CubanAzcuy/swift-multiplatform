import Foundation

/// Counts how many times each composable body ran (initial composition + recompositions).
/// Deliberately plain storage, not snapshot state: reading it must not invalidate anything.
/// Shown by the native status bar under the ComposeView, never inside the composition.
enum Recompositions {
    private(set) static var counts: [String: Int] = [:]
    private(set) static var order: [String] = []

    static func track(_ name: String) {
        if counts[name] == nil { order.append(name) }
        counts[name, default: 0] += 1
    }

    static func reset() {
        counts.removeAll()
        order.removeAll()
    }

    static var summary: String {
        order.map { "\($0) ×\(counts[$0] ?? 0)" }.joined(separator: "   ")
    }
}

/// Scopes the runtime actually re-ran (every composable, not only tracked screens), per frame.
/// Separate from the "recompose" time bar, which also includes applying state writes.
enum RecomposedScopes {
    private(set) static var lastFrame = 0
    private(set) static var total = 0
    private(set) static var framesWithRecomposition = 0
    static func record(_ n: Int) {
        lastFrame = n; total += n
        if n > 0 { framesWithRecomposition += 1 }
    }
    static func reset() { lastFrame = 0; total = 0; framesWithRecomposition = 0 }
}
