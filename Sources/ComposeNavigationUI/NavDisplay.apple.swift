/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if canImport(UIKit)
import UIKit
import MetalComposeRuntime
import MetalCompose

// NavigationStack's motion (cupertino/Navigation.swift): the page slides over from the side on UIKit's push spring,
// the page under it moves 30 % the other way and dims.

private let dimmed: Float = 0.1

private func slide(push: Bool, _ spec: AnimationSpec) -> ContentTransform {
    let under = CupertinoMotion.navigationParallax
    var transform = ContentTransform(
        targetContentEnter: slideInHorizontally(animationSpec: spec) { push ? $0 : -$0 * under },
        initialContentExit: slideOutHorizontally(animationSpec: spec) { push ? -$0 * under : $0 })
    transform.coveredDim = dimmed
    transform.coveredDimSpec = spec
    return transform
}

/// Reduce Motion: no slide, as `NavigationStack`.
private var still: ContentTransform { ContentTransform(targetContentEnter: .None, initialContentExit: .None) }

public func defaultTransitionSpec() -> NavTransitionSpec {
    { _ in CupertinoMotion.reduceMotion ? still : slide(push: true, CupertinoMotion.navigation) }
}
public func defaultPopTransitionSpec() -> NavTransitionSpec {
    { _ in CupertinoMotion.reduceMotion ? still : slide(push: false, CupertinoMotion.navigation) }
}
/// Linear, so that the pages are where the finger is; the spring after letting go moves the finger's place.
public func defaultPredictivePopTransitionSpec() -> NavPredictivePopTransitionSpec {
    { _, _ in slide(push: false, .tween(durationMillis: 300, easing: LinearEasing)) }
}

struct NavDim {
    var amount: Float = 0
    var spec = CupertinoMotion.navigation
    init() {}
    init(_ transform: ContentTransform) { amount = transform.coveredDim; spec = transform.coveredDimSpec }
}

/// A page of the Cupertino transition: an opaque ground while it moves, a shadow on top, the dimming below.
func navSceneLayer(_ scope: AnimatedContentScope, _ dim: NavDim, isBelow: Bool, isMoving: Bool, _ content: () -> Void) {
    let cupertino = dim.amount > 0, spec = dim.spec, amount = dim.amount
    let covered = scope.transition.animateFloat(transitionSpec: { _ in spec }, label: "nav dim") { $0 == .visible ? 0 : amount }
    let ground = cupertino && isMoving ? LocalColorScheme.current.background : nil
    Box(Modifier.empty.fillMaxSize()
            .graphicsLayer { $0.shadowElevation = cupertino && isMoving && !isBelow ? 16 : 0 }
            .drawWithContent { s in
                if let ground { s.drawRect(ground) }
                s.drawContent()
                if isBelow, covered.value > 0 { s.drawRect(Color(0, 0, 0, covered.value)) }
            }, content: content)
}
#endif
