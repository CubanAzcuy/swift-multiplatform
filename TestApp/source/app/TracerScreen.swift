import SwiftMultiplatformFoundation
import SwiftMultiplatform
import SwiftMultiplatformCupertino
import SwiftMultiplatformMaterial3
import SwiftMultiplatformRuntime

private final class PrintingCollector: RecompositionTracer.TraceCollector {
    private var printed = 0
    func beginSection(_ sectionName: String, flowIds: [Int64]) {}
    func endSection() {}
    func instantEvent(_ sectionName: String, stackTrace: [String], id: Int, flowIds: [Int64]) {
        guard printed < 6 else { return }
        printed += 1
        print("TRACER \(sectionName.prefix(60)) frames \(stackTrace.count)")
        for f in stackTrace.prefix(12) { print("TRACER   \(f.prefix(200))") }
        fflush(stdout)
    }
    func isEnabled() -> Bool { true }
}

/// Prints what RecompositionTracer says of a state that is written three times, with the call stacks.
@Composable
public func TracerScreen() {
    let count = remember { mutableStateOf(0) }
    LaunchedEffect(true) { _ in
        let handle = RecompositionTracer(PrintingCollector()).installTracing()
        for _ in 0..<3 { try? await Task.sleep(nanoseconds: 400_000_000); count.value += 1 }
        try? await Task.sleep(nanoseconds: 400_000_000)
        handle.cancel()
    }
    Text("Written \(count.value) times")
}
