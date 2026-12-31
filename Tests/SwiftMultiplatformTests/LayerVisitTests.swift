/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
// Modified for SwiftMultiplatform: a frame looks only at the layers that changed. HeadlessHost checks after every frame that none was missed.
#if os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
import XCTest
@testable import SwiftMultiplatform

/// xorshift: the same numbers for a seed on every machine.
private struct Dice {
    var state: UInt64
    init(seed: UInt64) { state = seed &* 0x9E37_79B9_7F4A_7C15 }
    mutating func roll(_ n: Int) -> Int {
        state ^= state << 13; state ^= state >> 7; state ^= state << 17
        return Int(state % UInt64(n))
    }
}

/// A layer that moves, with one inside that fades and changes its colour.
@Composable private func Cell(_ i: Int, _ moves: [MutableState<Double>], _ inks: [MutableState<Bool>]) {
    Box(Modifier.empty.graphicsLayer { $0.translationX = moves[i].value }.size(40, 40)) {
        Box(Modifier.empty.graphicsLayer { $0.alpha = 1 - moves[(i + 1) % 6].value / 100 }.size(20, 20)
            .drawBehind { $0.drawRect(inks[i].value ? Color(255, 0, 0) : Color(0, 0, 255)) })
    }
}

@MainActor
final class LayerVisitTests: XCTestCase {
    /// One layer of fifty moves: that one is looked at, with what holds it, and not the others.
    func testOnlyTheChangedLayerIsLookedAt() {
        let x = mutableStateOf(0.0)
        let host = HeadlessHost(width: 400, height: 800) {
            Column {
                for i in 0..<50 { Box(Modifier.empty.graphicsLayer { $0.translationX = i == 7 ? x.value : 0 }.size(10, 10).background(Color(0, 0, 255))) }
            }
        }
        x.value = 5; host.frame()
        XCTAssertEqual(host.view.changedProperties, 1)
        XCTAssertEqual(host.view.recordedLayers, 0)
        XCTAssertLessThan(host.view.writer.visited, 8)
        host.close()
    }

    /// Whatever changes, in whatever order: movement, drawing, elements that come and go, and a recording drawn in two places.
    func testNothingIsMissed() {
        for seed in UInt64(1)...6 {
            var dice = Dice(seed: seed)
            let moves = (0..<6).map { _ in mutableStateOf(0.0) }, inks = (0..<6).map { _ in mutableStateOf(false) }
            let shown = mutableStateOf(3), room = mutableStateOf(0.0), wrapped = mutableStateOf(false), twice = mutableStateOf(false), only = mutableStateOf(false)
            let host = HeadlessHost(width: 400, height: 800) {
                let copy = rememberGraphicsLayer()
                Column(Modifier.empty.padding(top: room.value)) {
                    Box(Modifier.empty.graphicsLayer { $0.rotationZ = moves[0].value }.drawWithContent { s in
                        if twice.value {
                            copy.record(s, size: s.size) { _ in s.drawContent() }
                            s.drawLayer(copy)
                        }
                        if !only.value || !twice.value { s.drawContent() }
                    }) {
                        Column { Cell(0, moves, inks); Cell(1, moves, inks) }
                    }
                    if wrapped.value { Box(Modifier.empty.graphicsLayer { $0.alpha = 0.5 }) { Cell(2, moves, inks) } } else { Cell(2, moves, inks) }
                    for i in 3..<(3 + shown.value) { key(i) { Cell(i, moves, inks) } }
                }
            }
            for _ in 0..<120 {
                for _ in 0...dice.roll(3) {
                    switch dice.roll(8) {
                    case 0, 1, 2: moves[dice.roll(6)].value = Double(dice.roll(90))
                    case 3: inks[dice.roll(6)].value.toggle()
                    case 4: shown.value = dice.roll(4)
                    case 5: room.value = Double(dice.roll(30))
                    case 6: wrapped.value.toggle()
                    default: if dice.roll(2) == 0 { twice.value.toggle() } else { only.value.toggle() }
                    }
                }
                host.frame()
                XCTAssertEqual(host.view.layersPassedBy, [], "seed \(seed)")
            }
            host.close()
        }
    }
}
#endif
