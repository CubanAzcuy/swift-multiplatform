import UIKit
import Foundation
import SwiftMultiplatform
import SwiftMultiplatformCupertino

/// Launch with MC_STRESS=1 to scroll lazy lists randomly every frame (reuse/prefetch fuzzing).
let stressEnabled = ProcessInfo.processInfo.environment["MC_STRESS"] != nil

func ScrollStress(_ state: LazyListState, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    guard stressEnabled else { return }
    LaunchedEffect("stress", file: file, line: line, column: column) { clock in
        var frames = 0
        while !Task.isCancelled {
            _ = await clock.awaitFrame()
            frames += 1
            let r = Int.random(in: 0..<100)
            if r < 3 { state.scrollToItem(Int.random(in: 0..<(r == 0 ? 2000 : 60))) }
            else { state.scrollBy(CGFloat.random(in: -400...400)) }
            if frames % 600 == 0 { FileHandle.standardError.write("stress: \(frames) frames, first=\(state.firstVisibleItemIndex)\n".data(using: .utf8)!) }
        }
    }
}
