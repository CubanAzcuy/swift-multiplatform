/*
 * Copyright 2024 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

func ProvideBasicTextContextMenu(modifier: Modifier = .empty, providableCompositionLocal: CompositionLocal<TextContextMenuProvider?>,
                                 contextMenu: @escaping (TextContextMenuSession, TextContextMenuDataProvider, @escaping () -> LayoutCoordinates) -> Void,
                                 file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    let layoutCoordinates = remember(file: file, line: line, column: column) { mutableStateOf(nil as LayoutCoordinates?) }
    let provider = remember(file: file, line: line, column: column &+ 1) { BasicTextContextMenuProvider(contextMenu) }
    provider.contextMenuBlock = contextMenu
    DisposableEffect(ObjectIdentifier(provider), file: file, line: line, column: column &+ 2) { { provider.cancel() } }
    CompositionLocalProvider(providableCompositionLocal.provides(provider), file: file, line: line, column: column &+ 3) {
        Box(modifier.onGloballyPositioned(file: file, line: line, column: column) { layoutCoordinates.value = $0 }, propagateMinConstraints: true,
            file: file, line: line, column: column &+ 4) {
            content()
            provider.ContextMenu { layoutCoordinates.value! }
        }
    }
}

final class BasicTextContextMenuProvider: TextContextMenuProvider {
    var contextMenuBlock: (TextContextMenuSession, TextContextMenuDataProvider, @escaping () -> LayoutCoordinates) -> Void
    private let mutatorMutex = MutatorMutex()
    private let session = mutableStateOf(nil as SessionImpl?)
    init(_ contextMenuBlock: @escaping (TextContextMenuSession, TextContextMenuDataProvider, @escaping () -> LayoutCoordinates) -> Void) {
        self.contextMenuBlock = contextMenuBlock
    }

    @MainActor func showTextContextMenu(_ dataProvider: TextContextMenuDataProvider) async {
        let localSession = SessionImpl(dataProvider)
        await mutatorMutex.mutate { [session] in
            session.value = localSession
            await localSession.awaitClose()
            if session.value === localSession { session.value = nil }
        }
    }
    func ContextMenu(_ anchorLayoutCoordinates: @escaping () -> LayoutCoordinates) {
        guard let s = session.value else { return }
        contextMenuBlock(s, s.dataProvider, anchorLayoutCoordinates)
    }
    func cancel() { session.value?.close() }

    final class SessionImpl: TextContextMenuSession {
        let dataProvider: TextContextMenuDataProvider
        private let channel = AsyncStream<Void>.makeStream()
        init(_ dataProvider: TextContextMenuDataProvider) { self.dataProvider = dataProvider }
        func close() { channel.continuation.finish() }
        func awaitClose() async { for await _ in channel.stream {} }
    }
}
#endif
