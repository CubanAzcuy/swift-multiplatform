import SwiftMultiplatformFoundation
import SwiftMultiplatform
import SwiftMultiplatformRuntime

private final class TextCacheTimes { var lines: [String] = [] }

/// Times measuring text again: through the cache all texts share, or with each text keeping its last layout too, as Compose does.
/// `own` has to be the first screen of a fresh start: the switch is read once.
@Composable
public func TextCacheScreen(_ own: Bool) {
    let times = remember { () -> TextCacheTimes in
        if own { setenv("SM_GOOGLE_TEXT_CACHE", "1", 1) }
        return TextCacheTimes()
    }
    let shown = remember { mutableStateOf("") }
    LaunchedEffect(true) { _ in
        for _ in 0..<5 { _ = await withFrameNanos() }
        shown.value = times.lines.joined(separator: "\n")
    }
    Column(Modifier.empty.fillMaxSize().padding(12)) {
        SwiftMultiplatform.Text("own \(own)\n" + shown.value)
        Layout(Modifier.empty.clipToBounds(), content: {
            for i in 0..<100 { SwiftMultiplatform.Text("Label \(i)") }
            for i in 0..<100 { SwiftMultiplatform.Text(String(repeating: "Paragraph \(i) with some words in it. ", count: 10)) }
        }) { texts, constraints in
            if times.lines.isEmpty { times.lines = timeTexts(texts) }
            return MeasureResult(width: 0, height: 0)
        }
    }
}

private func timeTexts(_ texts: [Measurable]) -> [String] {
    let labels = Array(texts.prefix(100)), long = Array(texts.suffix(100))
    var out: [String] = []
    for (name, group) in [("label", labels), ("paragraph", long)] {
        _ = timeOne(group, rounds: 2) { Constraints(minW: 0, maxW: 300, minH: 0, maxH: 1000 + CGFloat($0)) }
        _ = timeOne(group, rounds: 2) { Constraints(minW: 0, maxW: 300 + CGFloat($0 % 2), minH: 0, maxH: 1000) }
        let height = timeOne(group, rounds: 60) { Constraints(minW: 0, maxW: 300, minH: 0, maxH: 1000 + CGFloat($0)) }
        let flip = timeOne(group, rounds: 60) { Constraints(minW: 0, maxW: 300 + CGFloat($0 % 2), minH: 0, maxH: 1000) }
        let new = timeOne(group, rounds: 5) { Constraints(minW: 0, maxW: 200 + CGFloat($0), minH: 0, maxH: 1000) }
        out.append("\(name): height \(height) ns, two widths \(flip) ns, new width \(new) ns")
    }
    return out
}

/// The middle round's time for one text.
private func timeOne(_ texts: [Measurable], rounds: Int, _ constraints: (Int) -> Constraints) -> Int {
    var all: [Int] = []
    for r in 0..<rounds {
        let c = constraints(r), start = ContinuousClock.now
        for t in texts { _ = t.measure(c) }
        let d = (ContinuousClock.now - start).components
        all.append(Int(d.attoseconds / 1_000_000_000) / texts.count)
    }
    return all.sorted()[rounds / 2]
}
