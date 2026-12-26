// Compares per-frame scroll traces from ScrollMatchUITests (Compose vs UIScrollView).
// Usage: swift Tools/ScrollMatch.swift traces.txt
// Input lines: "TRACE <compose|native> t:y t:y ..." and "TRACE <mode> END" (runs in test order:
// Edge, Fling, Pull; compose then native each).
import Foundation

let text = try! String(contentsOfFile: CommandLine.arguments[1], encoding: .utf8)
var runs: [(String, [(Double, Double)])] = []
var cur: [(Double, Double)] = []
for line in text.split(separator: "\n") {
    let parts = line.split(separator: " ")
    guard parts.count >= 3 else { continue }
    if parts[2] == "END" { runs.append((String(parts[1]), cur)); cur = []; continue }
    for p in parts.dropFirst(2) {
        let kv = p.split(separator: ":"); if kv.count == 2, let t = Double(kv[0]), let y = Double(kv[1]) { cur.append((t, y)) }
    }
}
let names = ["edge", "edge", "fling", "fling", "pull", "pull"]
// The log window can include earlier passes: keep the last complete set.
if runs.count > names.count { runs = Array(runs.suffix(names.count)) }
// Runs are told apart by their place alone: anything but the six in order would be labelled, and reckoned, wrong.
guard runs.count == names.count, runs.enumerated().allSatisfy({ $0.element.0 == ($0.offset % 2 == 0 ? "compose" : "native") }) else {
    fatalError("need edge, fling, pull (compose then native each); got \(runs.map(\.0))")
}

func at(_ s: [(Double, Double)], _ t: Double) -> Double {
    guard let i = s.firstIndex(where: { $0.0 >= t }) else { return s.last?.1 ?? 0 }
    if i == 0 { return s[0].1 }
    let (t0, y0) = s[i - 1], (t1, y1) = s[i]
    return y0 + (y1 - y0) * (t - t0) / max(1e-6, t1 - t0)
}

for (k, run) in runs.enumerated() {
    let (mode, s0) = run
    guard s0.count > 3 else { print("\(names[k]) \(mode): empty"); continue }
    // Drop the static prefix.
    let y0 = s0[0].1
    guard let firstMove = s0.firstIndex(where: { abs($0.1 - y0) > 0.5 }) else { print("\(names[k]) \(mode): no motion"); continue }
    let s = Array(s0[max(0, firstMove - 1)...])
    // Velocities.
    var v: [(Double, Double)] = []
    // Over three frames: a late or doubled frame alone would be the peak.
    for i in 1..<s.count { let j = max(0, i - 3); v.append((s[i].0, (s[i].1 - s[j].1) / max(1e-4, s[i].0 - s[j].0))) }
    let name = names[k]
    var out = "\(name.padding(toLength: 6, withPad: " ", startingAt: 0)) \(mode.padding(toLength: 8, withPad: " ", startingAt: 0))"
    if name == "fling" {
        // Release = peak speed sample.
        let peak = v.max { abs($0.1) < abs($1.1) }!
        let tr = peak.0, yr = at(s, tr)
        let stopT = (v.last { abs($0.1) > 20 }?.0 ?? tr) - tr
        out += String(format: "v0 %6.0f  travel %6.0f  stop %.2fs | +0.25s %5.0f +0.5s %5.0f +1s %5.0f +2s %5.0f",
                      peak.1, s.last!.1 - yr, stopT, at(s, tr + 0.25) - yr, at(s, tr + 0.5) - yr, at(s, tr + 1) - yr, at(s, tr + 2) - yr)
    } else if name == "pull" {
        let minY = s.min { $0.1 < $1.1 }!
        // Release: last sample within 1 pt of the extreme.
        let rel = s.last { abs($0.1 - minY.1) < 1 }!
        let back = s.first { $0.0 > rel.0 && abs($0.1) < 1 }.map { String(format: "%.2fs", $0.0 - rel.0) } ?? "never"
        out += String(format: "max stretch %6.1f  settle %@ | +0.1s %6.1f +0.2s %6.1f +0.3s %6.1f +0.5s %6.1f +0.8s %6.1f",
                      minY.1, back, at(s, rel.0 + 0.1), at(s, rel.0 + 0.2), at(s, rel.0 + 0.3), at(s, rel.0 + 0.5), at(s, rel.0 + 0.8))
    } else {
        let minY = s.min { $0.1 < $1.1 }!
        let cross = s.first { $0.1 <= 0 }?.0 ?? minY.0
        let settle = s.first { $0.0 > minY.0 && abs($0.1) < 1 }.map { String(format: "%.2fs", $0.0 - cross) } ?? "never"
        let speedAtEdge = v.first { $0.0 >= cross }?.1 ?? 0
        out += String(format: "v@edge %6.0f  overshoot %6.1f  peak +%.2fs  settle %@ | +0.1s %6.1f +0.2s %6.1f +0.4s %6.1f",
                      speedAtEdge, minY.1, minY.0 - cross, settle, at(s, cross + 0.1), at(s, cross + 0.2), at(s, cross + 0.4))
    }
    print(out)
}
