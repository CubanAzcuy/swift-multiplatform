/*
 * Copyright 2025 The Android Open Source Project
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

public extension Modifier {
    /// Tells autofill what the text field holds: `.contentType(.Username)`; several with `+`.
    __consuming func contentType(_ contentType: ContentType) -> Modifier {
        #if os(Android)
        semantics { $0.contentType = contentType }.then(ContentTypeAutofillElement())
        #else
        semantics { $0.contentType = contentType }
        #endif
    }
}

#if os(Android)
/// AndroidAutofillManager's onPostAttach, onDetach and onEndApplyChanges, for any node with a content type: services hear that
/// it is on screen, and what was typed is committed when the last one has gone.
private struct ContentTypeAutofillElement: ModifierNodeElement {
    func create() -> ContentTypeAutofillNode { ContentTypeAutofillNode() }
    func update(_ node: ContentTypeAutofillNode) {}
}
private final class ContentTypeAutofillNode: ModifierNode {
    /// The semantics id that was said to be there.
    private var shown: Int32?
    private weak var view: ComposeView?
    override var shouldAutoInvalidate: Bool { false }
    override func onAttach() { appear() }
    override func onDetach() { leave() }
    /// The layout node is used for other content: the old one is gone, this is a new one.
    override func onReset() {
        leave()
        appear()
    }
    private func appear() {
        guard let owner, let view = owner.rootOwner as? ComposeView else { return }
        self.view = view
        shown = owner.semanticsId
        AndroidTextField.committable.insert(owner.semanticsId)
        view.ime(.autofillGone, Int(owner.semanticsId), 1)
    }
    private func leave() {
        guard let id = shown else { return }
        shown = nil
        view?.ime(.autofillGone, Int(id))
        guard AndroidTextField.committable.remove(id) != nil else { return }
        // After this round of composition, in case another one takes its place.
        DispatchQueue.main.async { [weak view] in if AndroidTextField.committable.isEmpty { view?.ime(.autofillCommit) } }
    }
}
#endif
#endif
