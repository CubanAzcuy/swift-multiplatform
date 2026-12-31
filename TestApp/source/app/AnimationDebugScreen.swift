import SwiftMultiplatformFoundation
import SwiftMultiplatform
import SwiftMultiplatformMaterial3
import SwiftMultiplatformRuntime

/// LookaheadAnimationVisualDebugging over a shared element that goes back and forth slowly. The lines are to be seen.
@Composable
public func AnimationDebugScreen() {
    let big = remember { mutableStateOf(false) }
    LaunchedEffect(true) { _ in
        while !Task.isCancelled { try? await Task.sleep(nanoseconds: 2_500_000_000); if !Task.isCancelled { big.value.toggle() } }
    }
    LookaheadAnimationVisualDebugging(isShowKeyLabelEnabled: true) {
        SharedTransitionLayout(Modifier.empty.fillMaxSize().background(Color(1, 1, 1))) { scope in
            AnimatedContent(big.value, modifier: Modifier.empty.fillMaxSize()) { av, isBig in
                let shared = Modifier.empty.sharedBounds(scope.rememberSharedContentState(key: "card"), animatedVisibilityScope: av,
                                                         boundsTransform: BoundsTransform { _, _ in .tween(durationMillis: 2000) })
                Box(Modifier.empty.fillMaxSize()) {
                    Box((isBig ? Modifier.empty.offset(x: 120, y: 360) : Modifier.empty.offset(x: 30, y: 60)).then(shared)
                        .size(isBig ? 200 : 90, isBig ? 160 : 90).background(isBig ? Color(0.6, 0.8, 1) : Color(1, 0.8, 0.6)))
                    if !isBig {
                        Box(Modifier.empty.offset(x: 230, y: 80).sharedElement(scope.rememberSharedContentState(key: "alone"), animatedVisibilityScope: av)
                            .size(90, 60).background(Color(0.9, 0.9, 0.7)))
                    }
                }
            }
        }
    }
}
