/*
 * Copyright 2023 The Android Open Source Project
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *      http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */
// Modified for SwiftMultiplatform: translated to Swift. Google also measures how wide the closed drawer is, and uses that nowhere; left out.
#if os(Android) || os(Linux)
import SwiftMultiplatform
import SwiftMultiplatformMaterial3
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

/// A drawer that opens over the content when it gets the focus.
public func ModalNavigationDrawer(drawerContent: @escaping (NavigationDrawerScope, DrawerValue) -> Void, modifier: Modifier = .empty, drawerState: DrawerState? = nil, scrimBrush: Brush? = nil,
                                  file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [SameFunction(drawerContent), modifier, drawerState as Any, scrimBrush as Any, SameClosure(f: content)]) {
        let own = rememberDrawerState(initialValue: .closed, file: file, line: line, column: column), state = drawerState ?? own
        let scrim = scrimBrush ?? .solid(LocalMaterialColorScheme.current.scrim.copy(alpha: 0.5))
        Box(modifier, file: file, line: line, column: column) {
            DrawerSheet(Modifier.zIndex(.greatestFiniteMagnitude).align(.centerStart), state, drawerContent)
            content()
            if state.currentValue == .open { Canvas(.fillMaxSize()) { $0.drawRect(scrim) } }
        }
    }
}

/// A drawer beside the content, which makes room when it opens.
public func NavigationDrawer(drawerContent: @escaping (NavigationDrawerScope, DrawerValue) -> Void, modifier: Modifier = .empty, drawerState: DrawerState? = nil,
                             file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [SameFunction(drawerContent), modifier, drawerState as Any, SameClosure(f: content)]) {
        let own = rememberDrawerState(initialValue: .closed, file: file, line: line, column: column)
        Row(modifier, file: file, line: line, column: column) {
            DrawerSheet(.empty, drawerState ?? own, drawerContent)
            content()
        }
    }
}

public enum DrawerValue: String { case closed, open }

public final class DrawerState {
    private let value: MutableState<DrawerValue>
    public init(_ initialValue: DrawerValue = .closed) { value = mutableStateOf(initialValue) }
    public var currentValue: DrawerValue { value.value }
    public func setValue(_ drawerValue: DrawerValue) { value.value = drawerValue }
    public static var Saver: SwiftMultiplatformRuntime.Saver<DrawerState, String> {
        SwiftMultiplatformRuntime.Saver(save: { $0.currentValue.rawValue }, restore: { DrawerValue(rawValue: $0).map { DrawerState($0) } })
    }
}

public func rememberDrawerState(initialValue: DrawerValue, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> DrawerState {
    rememberSaveable(saver: DrawerState.Saver, file: file, line: line, column: column) { DrawerState(initialValue) }
}

private final class DrawerFocus { var initializationComplete = false, state: FocusState? }

private func DrawerSheet(_ modifier: Modifier, _ drawerState: DrawerState, _ content: @escaping (NavigationDrawerScope, DrawerValue) -> Void,
                         file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    // Google keeps these two in states, which nothing composed reads.
    let focus = remember(file: file, line: line, column: column) { DrawerFocus() }, requester = remember(file: file, line: line, column: column &+ 1) { FocusRequester() }, current = drawerState.currentValue
    LaunchedEffect(current, file: file, line: line, column: column) { _ in
        if drawerState.currentValue == .open, focus.state?.hasFocus == false { _ = requester.requestFocus() }
        focus.initializationComplete = true
    }
    Box(Modifier.focusRequester(requester).animateContentSize().fillMaxHeight().then(modifier)
        .onFocusChanged(file: file, line: line, column: column) {
            focus.state = $0
            if focus.initializationComplete { drawerState.setValue($0.hasFocus ? .open : .closed) }
        }.focusGroup(), file: file, line: line, column: column) { content(NavigationDrawerScopeImpl(hasFocus: current == .open), current) }
}
#endif
