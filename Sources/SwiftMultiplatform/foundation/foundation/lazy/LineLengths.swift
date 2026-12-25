// How long a lazy list is, for its scroll bar: the measured size of every line it has shown, and their mean for the ones it hasn't.
// SwiftMultiplatform's own (Compose has no such thing; UITableView does the same with its estimated row heights).

/// Main sizes of a lazy layout's lines. Setting one and asking where one starts take log(count) steps.
struct LineLengths {
    private(set) var count = 0
    /// Measured size, or -1.
    private var sizes: [Double] = []
    // Fenwick trees: the sum and the number of the measured ones.
    private var sums: [Double] = []
    private var known: [Int32] = []
    private(set) var measuredCount = 0
    private var measuredSum = 0.0
    /// What tells a line again after the data changed: its first item's key.
    private var keys: [Int: AnyHashable] = [:]
    /// Taken for lines not measured yet. It stands still while a scroll bar shows, or every new row would move the bar.
    private(set) var estimate = 0.0
    mutating func updateEstimate() { if measuredCount > 0 { estimate = measuredSum / Double(measuredCount) } }

    func size(_ line: Int) -> Double? { sizes[line] >= 0 ? sizes[line] : nil }

    mutating func set(_ line: Int, _ size: Double, key: @autoclosure () -> AnyHashable) {
        guard line < count, sizes[line] != size else { return }
        let old = sizes[line], isNew = old < 0, change = isNew ? size : size - old
        sizes[line] = size
        measuredSum += change
        if isNew { measuredCount += 1; keys[line] = key() }
        var i = line + 1
        while i <= count {
            sums[i] += change
            if isNew { known[i] += 1 }
            i += i & -i
        }
    }

    mutating func reset(_ n: Int) {
        count = n
        sizes = Array(repeating: -1, count: n)
        sums = Array(repeating: 0, count: n + 1)
        known = Array(repeating: 0, count: n + 1)
        keys.removeAll()
        measuredCount = 0; measuredSum = 0
    }

    /// The data changed: lines are found again by their key. `line` is where a key is now, nil when it no longer begins a line.
    mutating func adopt(_ n: Int, key: (Int) -> AnyHashable, line: (AnyHashable) -> Int?) {
        if n == count, keys.allSatisfy({ key($0.key) == $0.value }) { return }
        let old = keys.map { (at: $0.key, key: $0.value, size: sizes[$0.key]) }
        reset(n)
        for o in old {
            // Where it was, as after an append: no look-up, which needs every key.
            if o.at < n, key(o.at) == o.key { set(o.at, o.size, key: o.key) }
            else if let l = line(o.key), l < n { set(l, o.size, key: o.key) }
        }
    }

    /// Where a line starts, `spacing` between the lines. `start(count)` is the end of the last one and the space after it.
    func start(_ line: Int, spacing: Double) -> Double {
        var i = min(line, count), sum = 0.0, n = 0
        let l = i
        while i > 0 { sum += sums[i]; n += Int(known[i]); i -= i & -i }
        return sum + Double(l - n) * estimate + Double(l) * spacing
    }
    func length(spacing: Double) -> Double { count == 0 ? 0 : start(count, spacing: spacing) - spacing }

    /// The line at a position, and how far into it that is.
    func line(at position: Double, spacing: Double) -> (line: Int, offset: Double) {
        guard count > 0, position > 0 else { return (0, 0) }
        var lo = 0, hi = count - 1
        while lo < hi { let mid = (lo + hi + 1) / 2; if start(mid, spacing: spacing) <= position { lo = mid } else { hi = mid - 1 } }
        return (lo, position - start(lo, spacing: spacing))
    }
}
