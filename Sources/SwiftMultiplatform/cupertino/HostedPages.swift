/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime

/// The navigation bars of pages that something else keeps and moves (SwiftMultiplatformNavigationUI's `NavDisplay`): the same bar, large
/// title and toolbars as in a `NavigationStack`. A page gets a bar once it declares something for it (`NavigationTitle`,
/// `ToolbarItem`, `Searchable`, …); until then it is drawn as if this were not here.
public final class CupertinoPages {
    let nav = NavigationController()
    private var pages: [String: NavigationPage] = [:]
    private var onBack: (Int) -> Void = { _ in }
    /// The bar's back button.
    public var onBackButton: () -> Void = {}

    /// A bar's button with an id was tapped.
    public var onAction: (_ page: String, _ id: String) -> Void = { _, _ in }

    public init() {
        nav.onHostedPop = { [unowned self] in onBack($0) }
    }

    /// The back stack as it is now, the first page first. `back` takes pages off it.
    public func update(keys: [String], back: @escaping (Int) -> Void) {
        onBack = back
        let stack = keys.map(page)
        SideEffect { [self] in
            let above = Array(stack.dropFirst()), before = nav.pages.value, rootChanged = nav.root !== stack.first
            nav.root = stack.first
            guard rootChanged || above.count != before.count || !zip(above, before).allSatisfy({ $0 === $1 }) else { return }
            // The page that leaves keeps the look it had: it is still asked whether its title is large.
            if let last = before.last, !stack.contains(where: { $0 === last }) { nav.outgoing.value = last }
            else if let o = nav.outgoing.value, stack.contains(where: { $0 === o }) { nav.outgoing.value = nil }
            nav.pages.value = above
            pages = pages.filter { _, p in p === nav.outgoing.value || stack.contains { $0 === p } }
        }
    }

    func page(_ key: String) -> NavigationPage {
        if let p = pages[key] { return p }
        let p = NavigationPage(id: nav.nextId, content: {})
        nav.nextId += 1
        p.onAction = { [unowned self] in onAction(key, $0) }
        pages[key] = p
        return p
    }

    /// The page is off the screen: covered, or gone for good.
    func left(_ key: String) {
        guard let p = pages[key], p !== nav.root, !nav.pages.untrackedValue.contains(where: { $0 === p }) else { return }
        pages[key] = nil
        if nav.outgoing.untrackedValue === p { nav.outgoing.value = nil }
    }
}

/// How a hosted page moves at the moment, for its bar's items, which stay where they are while pages slide.
public final class CupertinoPageMotion {
    /// 1 = there, 0 = gone; nil = it moves in some other way, and its bar moves with it.
    public var presence: (() -> Float)?
    /// It is the page the other one covers or uncovers.
    public var isBelow = false
    /// How wide what moves is.
    public var width: CGFloat = 0
    public init() {}
}

/// One page of `pages`, with its bar. `previous` is the page a back goes to; nil = there is none.
public func CupertinoPage(_ pages: CupertinoPages, key contentKey: String, previous: String?, motion: CupertinoPageMotion,
                          content: @escaping () -> Void) {
    let page = pages.page(contentKey), nav = pages.nav
    nav.mirrored = LocalLayoutDirection.current == .rtl
    let backTitle = previous.map { pages.page($0).title.value ?? "Back" }
    // The back button appears with a page right above the first one.
    let first = previous != nil && nav.pages.value.first.map { $0 === page } ?? true
    page.hostedMotion = { [unowned motion] in
        guard let presence = motion.presence.map({ CGFloat($0()) }), presence < 1 else { return NavBarTransition() }
        return motion.isBelow
            ? NavBarTransition(pageShift: -motion.width * CupertinoMotion.navigationParallax * (1 - presence) * nav.forward, presence: presence, titleTravel: -1)
            : NavBarTransition(pageShift: motion.width * (1 - presence) * nav.forward, presence: presence, titleTravel: 1, backAppears: first)
    }
    DisposableEffect(ObjectIdentifier(pages), contentKey) { { pages.left(contentKey) } }
    // The content runs again when it is another one (as any composable's does), and not for each step of a transition or when only its bar changes.
    let generation = remember { Ref(0) }, held = remember { Ref(SameClosure(f: content)) }, given = SameClosure(f: content)
    if held.value != given { held.value = given; generation.value &+= 1 }
    let version = generation.value
    CompositionLocalProvider(LocalHostedPage.provides(page)) {
        restartable(siteKey(#fileID, #line, #column), [page.id, previous != nil, backTitle ?? "", version]) {
            PageScaffold(page: page, isRoot: previous == nil, showsBack: previous != nil, backTitle: backTitle, nav: nav,
                         contentVersion: version, hosted: true, onBack: { pages.onBackButton() }) {
                Box(Modifier.fillMaxSize(), content: content)
            }
        }
    }
}

/// The page around, before it has a bar: `LocalNavigationPage` is nil then, as for any page without one.
let LocalHostedPage = staticCompositionLocalOf { Optional<NavigationPage>.none }
/// The page that `NavigationTitle` and the others called here belong to.
var declaringPage: NavigationPage? { LocalNavigationPage.current ?? LocalHostedPage.current }
#endif
