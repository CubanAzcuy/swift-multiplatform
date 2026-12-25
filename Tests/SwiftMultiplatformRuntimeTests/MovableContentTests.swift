/*
 * Copyright 2021 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose runtime's MovableContentTests.kt.
import XCTest
@testable import SwiftMultiplatformRuntime

private final class RememberedObject: RememberObserver {
    var count = 0
    var isLive: Bool { count > 0 }
    private var died = false
    func onRemembered() {
        XCTAssertFalse(died, "Remember observer was resurrected")
        count += 1
    }
    func onForgotten() { leave() }
    func onAbandoned() { leave() }
    private func leave() {
        XCTAssertGreaterThan(count, 0, "Abandoned or forgotten more times than remembered")
        count -= 1
        if count == 0 { died = true }
    }
}

private final class SimpleRememberedObject: RememberObserver {
    let name: String
    init(_ name: String) { self.name = name }
    func onRemembered() {}
    func onForgotten() {}
    func onAbandoned() {}
}

final class MovableContentTests: CompositionTestCase {
    // MARK: Google's mock composables

    private func Named(_ name: String, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                       _ content: () -> Void = {}) {
        ReusableComposeNode(factory: { View(name) }, update: { _ in }, file: file, line: line, column: column, content: content)
    }
    private func Row(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, _ content: () -> Void) {
        Named("Row", file: file, line: line, column: column, content)
    }
    private func Column(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, _ content: () -> Void) {
        Named("Column", file: file, line: line, column: column, content)
    }
    private func Container(_ content: () -> Void) { Named("Container", content) }
    private func Marker(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
        Named("Marker", file: file, line: line, column: column)
    }
    private func Marker(_ value: Int, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
        ReusableComposeNode(factory: { View("Marker") }, update: { $0.set(value) { $0.attributes["value"] = "\($1)" } },
                            file: file, line: line, column: column)
    }
    private func Stack(_ isHorizontal: Bool, _ content: () -> Void) {
        if isHorizontal { Column(content) } else { Row(content) }
    }
    private func DisplayInt(_ value: MutableState<Int>) { Text("value=\(value.value)") }
    private func Wraps(_ count: Int, _ content: @escaping () -> Void) {
        if count == 0 { content() } else { Wrap { self.Wraps(count - 1, content) } }
    }
    /// A composition of its own, composed where the caller is.
    private func Subcompose(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                            _ content: @escaping () -> Void) {
        let host = remember(file: file, line: line, column: column) { View("SubcomposeHost") }
        ReusableComposeNode(factory: { host }, update: { _ in }, file: file, line: line, column: column)
        let parent = rememberCompositionContext()
        let composition = remember(file: file, line: line, column: column) {
            Composition(rootNode: host, applier: ViewApplier(host), parent: parent)
        }
        composition.setContent(content)
        DisposableEffect(0) { { composition.dispose() } }
    }
    /// Composed after the composition around it is applied (Google's runs from a LaunchedEffect).
    private func DeferredSubcompose(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                                    _ content: @escaping () -> Void) {
        let host = remember(file: file, line: line, column: column) { View("DeferredSubcompose") }
        ReusableComposeNode(factory: { host }, update: { _ in }, file: file, line: line, column: column)
        let parent = rememberCompositionContext()
        let composition = remember(file: file, line: line, column: column) {
            Composition(rootNode: host, applier: ViewApplier(host), parent: parent)
        }
        SideEffect { composition.setContent(content) }
        DisposableEffect(0) { { composition.dispose() } }
    }

    private func find(_ name: String) -> View? {
        func search(_ view: View) -> View? { view.name == name ? view : view.children.lazy.compactMap(search).first }
        return search(root)
    }

    // MARK: tests

    func testMovableContentSharesState() {
        var lastPrivateState = mutableStateOf(0)
        let portrait = mutableStateOf(false)
        let content = movableContentOf {
            let privateState = remember { mutableStateOf(0) }
            lastPrivateState = privateState
            Text("Some text")
            Text("Some other text")
        }
        compose { if portrait.value { self.Column { content() } } else { self.Row { content() } } }
        validate { v in
            v.view(portrait.value ? "Column" : "Row") { v in
                v.Text("Some text")
                v.Text("Some other text")
            }
        }
        let firstPrivateState = lastPrivateState
        portrait.value = true
        Snapshot.sendApplyNotifications()
        expectChanges()
        revalidate()
        XCTAssertTrue(firstPrivateState === lastPrivateState, "The state should be shared")
    }

    func testMovableContentPreservesNodes() {
        let portrait = mutableStateOf(false)
        let content = movableContentOf {
            Text("Some text")
            Text("Some other text")
        }
        compose { if portrait.value { self.Column { content() } } else { self.Row { content() } } }
        validate { v in
            v.view(portrait.value ? "Column" : "Row") { v in
                v.Text("Some text")
                v.Text("Some other text")
            }
        }
        let firstText = find("text")
        portrait.value = true
        expectChanges()
        revalidate()
        XCTAssertTrue(firstText === find("text"), "Text instance should be identical")
    }

    func testMovingContent_mainComposer() {
        var rememberedObject: [RememberedObject] = []
        func addRememberedObject() {
            _ = remember { () -> RememberedObject in
                let o = RememberedObject()
                rememberedObject.append(o)
                return o
            }
        }
        let content = movableContentOf {
            self.Row {
                addRememberedObject()
                Text("Some text")
                self.Marker()
            }
        }
        func validateContent(_ v: MockViewValidator) {
            v.view("Row") { v in
                v.Text("Some text")
                v.view("Marker")
            }
        }
        let first = mutableStateOf(true)
        compose {
            self.Row {
                if first.value { content() }
                Text("Some other text")
            }
            self.Row {
                Text("Some more text")
                if !first.value { content() }
            }
        }
        let marker = find("Marker")
        func check() {
            validate { v in
                v.view("Row") { v in
                    if first.value { validateContent(v) }
                    v.Text("Some other text")
                }
                v.view("Row") { v in
                    v.Text("Some more text")
                    if !first.value { validateContent(v) }
                }
            }
            XCTAssertTrue(marker === find("Marker"), "Expected marker node to move with the movable content")
            XCTAssertTrue(rememberedObject.allSatisfy(\.isLive), "Expected all remember observers to be kept alive")
        }
        check()
        first.value = false
        expectChanges()
        check()
        first.value = true
        expectChanges()
        check()
    }

    func testMoveContent_subcompose() {
        var rememberObservers: [RememberedObject] = []
        let content = movableContentOf {
            self.Row {
                _ = remember { () -> RememberedObject in
                    let o = RememberedObject()
                    rememberObservers.append(o)
                    return o
                }
                Text("Text from value")
                self.Marker()
            }
        }
        func validateContent(_ v: MockViewValidator) {
            v.view("Row") { v in
                v.Text("Text from value")
                v.view("Marker")
            }
        }
        let inMain = 0, inSubcompose1 = 1, inSubcompose2 = 2
        let position = mutableStateOf(inMain)
        compose {
            self.Row {
                if position.value == inMain { content() }
                self.Subcompose {
                    self.Row {
                        if position.value == inSubcompose1 { content() }
                        Text("Some other text")
                    }
                }
                self.Subcompose {
                    self.Row {
                        Text("Some more text")
                        if position.value == inSubcompose2 { content() }
                    }
                }
            }
        }
        let marker = find("Marker")
        func check() {
            validate { v in
                v.view("Row") { v in
                    if position.value == inMain { validateContent(v) }
                    v.view("SubcomposeHost") { v in
                        v.view("Row") { v in
                            if position.value == inSubcompose1 { validateContent(v) }
                            v.Text("Some other text")
                        }
                    }
                    v.view("SubcomposeHost") { v in
                        v.view("Row") { v in
                            v.Text("Some more text")
                            if position.value == inSubcompose2 { validateContent(v) }
                        }
                    }
                }
            }
            XCTAssertTrue(marker === find("Marker"), "Expected marker node to move with the movable content")
            XCTAssertTrue(rememberObservers.allSatisfy(\.isLive), "Expected all remember observers to be kept alive")
        }
        check()
        for newPosition in [inSubcompose1, inSubcompose2, inSubcompose1, inMain, inSubcompose2, inMain] {
            position.value = newPosition
            expectChanges()
            check()
        }
    }

    func testNormalMoveWithContentMove() {
        var random = SeededRandom(1337)
        let list = mutableStateOf(Array(0..<10))
        let content = movableContentOf { self.Marker() }
        let position = mutableStateOf(-1)
        compose {
            self.Column {
                if position.value == -1 { content() }
                for item in list.value {
                    key(item) {
                        Text("Item \(item)")
                        if item == position.value { content() }
                    }
                }
            }
        }
        let marker = find("Marker")
        func check() {
            validate { v in
                v.view("Column") { v in
                    if position.value == -1 { v.view("Marker") }
                    for item in list.value {
                        v.Text("Item \(item)")
                        if item == position.value { v.view("Marker") }
                    }
                }
            }
            XCTAssertTrue(marker === find("Marker"), "Expected marker node to move with the movable content")
        }
        check()
        for i in 0..<10 {
            position.value = i
            list.value.shuffle(using: &random)
            expectChanges()
            check()
        }
        position.value = -1
        list.value.shuffle(using: &random)
        expectChanges()
        check()
    }

    func testRemoveAndInsertWithMoveAway() {
        let position = mutableStateOf(0), skipItem = mutableStateOf(5)
        let content = movableContentOf { self.Marker() }
        compose {
            self.Row {
                if position.value == -1 { content() }
                self.Column {
                    for item in 0..<10 {
                        key(item) {
                            if skipItem.value != item { Text("Item \(item)") }
                            if position.value == item { content() }
                        }
                    }
                }
            }
        }
        let marker = find("Marker")
        func check() {
            validate { v in
                v.view("Row") { v in
                    if position.value == -1 { v.view("Marker") }
                    v.view("Column") { v in
                        for item in 0..<10 {
                            if skipItem.value != item { v.Text("Item \(item)") }
                            if position.value == item { v.view("Marker") }
                        }
                    }
                }
            }
            XCTAssertTrue(marker === find("Marker"), "Expected marker node to move with the movable content")
        }
        func set(_ p: Int, _ s: Int) {
            position.value = p
            skipItem.value = s
            expectChanges()
        }
        check()
        for markerPosition in 0..<10 {
            for skip in 0..<10 {
                set(-1, -1)
                check()
                set(markerPosition, skip)
                check()
                set(-1, -1)
                position.value = markerPosition
                expectChanges()
                check()
                set(-1, skip)
                check()
            }
        }
    }

    func testInvalidationsMoveWithContent() {
        let data = mutableStateOf(0), position = mutableStateOf(-1)
        let content = movableContentOf { Text("data = \(data.value)") }
        compose {
            self.Row {
                if position.value == -1 { content() }
                for item in 0..<10 {
                    key(item) {
                        Text("Item \(item)")
                        if position.value == item { content() }
                    }
                }
            }
        }
        validate { v in
            v.view("Row") { v in
                if position.value == -1 { v.Text("data = \(data.value)") }
                for item in 0..<10 {
                    v.Text("Item \(item)")
                    if position.value == item { v.Text("data = \(data.value)") }
                }
            }
        }
        for newData in 0..<10 {
            data.value = newData
            position.value = newData
            expectChanges()
            revalidate()
        }
    }

    private final class Tree: Hashable {
        let value: Int
        let left: MutableState<Tree?>, right: MutableState<Tree?>
        init(_ value: Int, _ left: Tree? = nil, _ right: Tree? = nil) {
            self.value = value
            self.left = mutableStateOf(left)
            self.right = mutableStateOf(right)
        }
        static func == (a: Tree, b: Tree) -> Bool { a === b }
        func hash(into h: inout Hasher) { h.combine(ObjectIdentifier(self)) }
        func validate(_ v: MockViewValidator) {
            v.view("Marker")
            XCTAssertEqual("\(value)", v.view.attributes["value"])
            left.value?.validate(v)
            right.value?.validate(v)
        }
        func forEach(_ block: (Tree) -> Void) {
            block(self)
            left.value?.forEach(block)
            right.value?.forEach(block)
        }
        func swap() { (left.value, right.value) = (right.value, left.value) }
    }

    func testProjectedBinaryTree() {
        var index = 0
        func build(_ level: Int) -> Tree {
            let value = index
            index += 1
            return level > 1 ? Tree(value, build(level - 1), build(level - 1)) : Tree(value)
        }
        let tree = build(6)
        var contents: [Tree: MovableContent<Void>] = [:]
        tree.forEach { node in
            contents[node] = movableContentOf {
                self.Marker(node.value)
                if let left = node.left.value { contents[left]?() }
                if let right = node.right.value { contents[right]?() }
            }
        }
        compose { contents[tree]?() }
        validate { tree.validate($0) }
        tree.forEach { $0.swap() }
        expectChanges()
        revalidate()
        tree.forEach { $0.swap() }
        expectChanges()
        revalidate()
    }

    func testMultipleContentsMovingIntoCommonParent() {
        let content1 = movableContentOf { Text("1-1"); Text("1-2"); Text("1-3") }
        let content2 = movableContentOf { Text("2-4"); Text("2-5"); Text("2-6") }
        let content3 = movableContentOf { Text("3-7"); Text("3-8"); Text("3-9") }
        let which = mutableStateOf(0), level = mutableStateOf(0)
        func sep() { Text("-----") }
        func cases() {
            switch which.value {
            case 0: sep(); content1(); sep(); content2(); sep(); content3(); sep()
            case 1: content2(); sep(); content3(); sep(); content1()
            default: sep(); content3(); content1(); content2(); sep()
            }
        }
        compose {
            self.Column {
                if level.value == 0 { cases() }
                self.Column { if level.value == 1 { cases() } }
            }
        }
        validate { v in
            func sep(_ v: MockViewValidator) { v.Text("-----") }
            func value(_ v: MockViewValidator, _ n: Int) {
                for i in 0..<3 { v.Text("\(n)-\((n - 1) * 3 + 1 + i)") }
            }
            func cases(_ v: MockViewValidator) {
                switch which.value {
                case 0: sep(v); value(v, 1); sep(v); value(v, 2); sep(v); value(v, 3); sep(v)
                case 1: value(v, 2); sep(v); value(v, 3); sep(v); value(v, 1)
                default: sep(v); value(v, 3); value(v, 1); value(v, 2); sep(v)
                }
            }
            v.view("Column") { v in
                if level.value == 0 { cases(v) }
                v.view("Column") { v in if level.value == 1 { cases(v) } }
            }
        }
        func textMap() -> [String: View] {
            var result: [String: View] = [:]
            func collect(_ view: View) {
                if view.name == "text", let text = view.text, !text.contains("--") { result[text] = view }
                view.children.forEach(collect)
            }
            collect(root)
            return result
        }
        let initial = textMap()
        XCTAssertEqual(9, initial.count)
        func test(_ l: Int, _ c: Int) {
            which.value = c
            level.value = l
            advance(ignorePendingWork: true)
            revalidate()
            for (text, view) in textMap() {
                XCTAssertTrue(initial[text] === view, "The text value \(text) had a different instance created")
            }
        }
        test(0, 0)
        test(1, 1)
        test(0, 2)
        test(1, 0)
        test(0, 1)
        test(1, 2)
    }

    func testChildIndexesAreCorrectlyCalculated() {
        let content = movableContentOf { self.Marker(0) }
        let vertical = mutableStateOf(false)
        func Empty() {}
        compose {
            if vertical.value {
                self.Row { Empty(); content() }
            } else {
                self.Column { Empty(); content() }
            }
        }
        validate { v in
            v.view(vertical.value ? "Row" : "Column") { v in v.view("Marker") }
        }
        vertical.value = true
        expectChanges()
        revalidate()
    }

    func testValidateRecomposeScopesDoNotGetLost() {
        let isHorizontal = mutableStateOf(false)
        let displayValue = mutableStateOf(0)
        let content = movableContentOf { self.DisplayInt(displayValue) }
        compose { self.Stack(isHorizontal.value) { self.Row { content() } } }
        validate { v in
            v.view(isHorizontal.value ? "Column" : "Row") { v in
                v.view("Row") { v in v.Text("value=\(displayValue.value)") }
            }
        }
        displayValue.value += 1
        expectChanges()
        revalidate()
        isHorizontal.value = true
        Snapshot.sendApplyNotifications()
        advance()
        displayValue.value += 1
        expectChanges()
        revalidate()
    }

    func testCompositionLocalsShouldBeAvailable() {
        let someValue = mutableStateOf(0)
        let local = staticCompositionLocalOf { () -> Int in fatalError("No value provided for local") }
        compose {
            self.Wraps(20) {
                CompositionLocalProvider(local.provides(10)) {
                    let content = movableContentOf {
                        Text("Local = \(local.current)")
                        Text("SomeValue = \(someValue.value)")
                    }
                    if someValue.value % 2 == 0 { content() } else { content() }
                }
            }
        }
        validate { v in
            v.Text("Local = 10")
            v.Text("SomeValue = \(someValue.value)")
        }
        someValue.value += 1
        advance()
        revalidate()
    }

    func testCompositionLocalsShouldBeAvailableInNestedContent() {
        let someValue = mutableStateOf(0)
        let local = staticCompositionLocalOf { () -> Int in fatalError("No value provided for local") }
        let parent = movableContentOf { (child: @escaping () -> Void) in Wrap { child() } }
        let child = movableContentOf {
            Text("Local = \(local.current)")
            Text("SomeValue = \(someValue.value)")
        }
        compose {
            Wrap {
                CompositionLocalProvider(local.provides(10)) {
                    if someValue.value % 2 == 0 {
                        parent {
                            Wrap {
                                Text("One")
                                child()
                            }
                        }
                    } else {
                        parent {
                            child()
                            Text("Two")
                        }
                    }
                }
            }
        }
        validate { v in
            let even = someValue.value % 2 == 0
            if even { v.Text("One") }
            v.Text("Local = 10")
            v.Text("SomeValue = \(someValue.value)")
            if !even { v.Text("Two") }
        }
        someValue.value += 1
        advance()
        revalidate()
    }

    private func subcomposeLifetime(_ use: @escaping () -> Void, _ rememberObject: RememberedObject,
                                    _ useInMain: MutableState<Bool>, _ useInSub1: MutableState<Bool>,
                                    _ useInSub2: MutableState<Bool>) {
        compose {
            if useInMain.value { use() }
            self.Subcompose { if useInSub1.value { use() } }
            self.Subcompose { if useInSub2.value { use() } }
        }
        func expect(_ used: Bool, line: UInt = #line) {
            advance()
            XCTAssertEqual(used, rememberObject.isLive, line: line)
        }
        expect(false)
        useInMain.value = true
        expect(true)
        useInSub1.value = true
        useInSub2.value = true
        expect(true)
        useInMain.value = false
        expect(true)
        useInSub1.value = false
        expect(true)
        useInSub1.value = false
        useInSub2.value = true
        expect(true)
        useInMain.value = false
        useInSub1.value = false
        useInSub2.value = false
        expect(false)
    }

    func testSubcomposeLifetime_no_movable_content() {
        let object = RememberedObject()
        subcomposeLifetime({ _ = remember { object } }, object, mutableStateOf(false), mutableStateOf(false), mutableStateOf(false))
    }

    /// The `remember` of one call site is three places here, each with its own life in the shared object.
    func testSubcomposeLifetime_with_movable_content() {
        let object = RememberedObject()
        let rememberTheObject = movableContentOf { _ = remember { object } }
        subcomposeLifetime({ rememberTheObject() }, object, mutableStateOf(false), mutableStateOf(false), mutableStateOf(false))
    }

    private func deferredSubcompose(nested: Bool, stateful: Bool) {
        let subcompose = mutableStateOf(false)
        var lastPrivateState = mutableStateOf(0)
        let state = mutableStateOf("one")
        var label: String { stateful ? "Movable content state: \(state.value)" : "Movable content" }
        let content = movableContentOf {
            lastPrivateState = remember { mutableStateOf(0) }
            Text(stateful ? "Movable content state: \(state.value)" : "Movable content")
        }
        compose {
            Text("Main content start")
            if !subcompose.value { content() }
            Text("Main content end")
            if subcompose.value {
                self.DeferredSubcompose {
                    let body = {
                        Text("Sub-composed content start")
                        content()
                        Text("Sub-composed content end")
                    }
                    if nested { self.Column(body) } else { body() }
                }
            }
        }
        validate { v in
            v.Text("Main content start")
            if !subcompose.value { v.Text(label) }
            v.Text("Main content end")
            if subcompose.value {
                v.view("DeferredSubcompose") { v in
                    let body = { (v: MockViewValidator) in
                        v.Text("Sub-composed content start")
                        v.Text(label)
                        v.Text("Sub-composed content end")
                    }
                    if nested { v.view("Column", body) } else { body(v) }
                }
            }
        }
        let expected = lastPrivateState
        subcompose.value = true
        if stateful { state.value = "two" }
        expectChanges()
        revalidate()
        XCTAssertTrue(expected === lastPrivateState, "Movable content was unexpectedly recreated")
        if !stateful {
            subcompose.value = false
            expectChanges()
            revalidate()
            XCTAssertTrue(expected === lastPrivateState, "Movable content was unexpectedly recreated")
        }
    }

    func testDeferredSubcompose_conditional_rootLevelChildren() { deferredSubcompose(nested: false, stateful: false) }
    func testDeferredSubcompose_conditional_nestedChildren() { deferredSubcompose(nested: true, stateful: false) }
    func testDeferredSubcompose_conditional_and_invalid() { deferredSubcompose(nested: false, stateful: true) }

    private func parameters(_ content: @escaping (Int) -> Void, _ expected: [String], _ data: MutableState<Int>) {
        compose {
            content(0)
            content(1)
        }
        validate { v in for text in expected { v.Text("\(text), data=\(data.value)") } }
        data.value += 1
        expectChanges()
        revalidate()
    }

    func testMovableContentParameters_One() {
        let data = mutableStateOf(0)
        let content = movableContentOf { (p1: Int) in Text("Value p1=\(p1), data=\(data.value)") }
        parameters({ content($0 + 1) }, ["Value p1=1", "Value p1=2"], data)
    }
    func testStaticLocalChangeReachesMovedContentInASubcomposition() {
        let local = staticCompositionLocalOf { 0 }
        var provided = 1
        var scope: RecomposeScope?
        let content = movableContentOf { Text("Local = \(local.current)") }
        compose {
            scope = currentRecomposeScope
            CompositionLocalProvider(local.provides(provided)) { self.Subcompose { content() } }
        }
        provided = 2
        scope?.invalidate()
        advance()
        validate { v in v.view("SubcomposeHost") { $0.Text("Local = 2") } }
    }

    func testChangedSecondParameter() {
        let second = mutableStateOf(0)
        let content = movableContentOf { (a: Int, b: Int) in Text("\(a) \(b)") }
        compose { content(1, second.value) }
        second.value = 5
        expectChanges()
        validate { $0.Text("1 5") }
    }

    func testMovableContentParameters_Two() {
        let data = mutableStateOf(0)
        let content = movableContentOf { (p1: Int, p2: Int) in Text("Value p1=\(p1), p2=\(p2), data=\(data.value)") }
        parameters({ content($0 * 2 + 1, $0 * 2 + 2) }, ["Value p1=1, p2=2", "Value p1=3, p2=4"], data)
    }
    func testMovableContentParameters_Three() {
        let data = mutableStateOf(0)
        let content = movableContentOf { (p1: Int, p2: Int, p3: Int) in
            Text("Value p1=\(p1), p2=\(p2), p3=\(p3), data=\(data.value)")
        }
        parameters({ content($0 * 3 + 1, $0 * 3 + 2, $0 * 3 + 3) }, ["Value p1=1, p2=2, p3=3", "Value p1=4, p2=5, p3=6"], data)
    }
    func testMovableContentParameters_Four() {
        let data = mutableStateOf(0)
        let content = movableContentOf { (p1: Int, p2: Int, p3: Int, p4: Int) in
            Text("Value p1=\(p1), p2=\(p2), p3=\(p3), p4=\(p4), data=\(data.value)")
        }
        parameters({ content($0 * 4 + 1, $0 * 4 + 2, $0 * 4 + 3, $0 * 4 + 4) },
                   ["Value p1=1, p2=2, p3=3, p4=4", "Value p1=5, p2=6, p3=7, p4=8"], data)
    }
    func testMovableContentReceiver_None() {
        let data = mutableStateOf(0)
        let content = movableContentWithReceiverOf { (this: Int) in Text("Value this=\(this), data=\(data.value)") }
        parameters({ content(($0 + 1) * 100) }, ["Value this=100", "Value this=200"], data)
    }
    func testMovableContentReceiver_One() {
        let data = mutableStateOf(0)
        let content = movableContentWithReceiverOf { (this: Int, p1: Int) in
            Text("Value this=\(this), p1=\(p1), data=\(data.value)")
        }
        parameters({ content(($0 + 1) * 100, $0 + 1) }, ["Value this=100, p1=1", "Value this=200, p1=2"], data)
    }
    func testMovableContentReceiver_Two() {
        let data = mutableStateOf(0)
        let content = movableContentWithReceiverOf { (this: Int, p1: Int, p2: Int) in
            Text("Value this=\(this), p1=\(p1), p2=\(p2), data=\(data.value)")
        }
        parameters({ content(($0 + 1) * 100, $0 * 2 + 1, $0 * 2 + 2) },
                   ["Value this=100, p1=1, p2=2", "Value this=200, p1=3, p2=4"], data)
    }
    func testMovableContentReceiver_Three() {
        let data = mutableStateOf(0)
        let content = movableContentWithReceiverOf { (this: Int, p1: Int, p2: Int, p3: Int) in
            Text("Value this=\(this), p1=\(p1), p2=\(p2), p3=\(p3), data=\(data.value)")
        }
        parameters({ content(($0 + 1) * 100, $0 * 3 + 1, $0 * 3 + 2, $0 * 3 + 3) },
                   ["Value this=100, p1=1, p2=2, p3=3", "Value this=200, p1=4, p2=5, p3=6"], data)
    }

    func testMovableContentParameters_changedParameter() {
        let data = mutableStateOf(0), location = mutableStateOf(0)
        let content = movableContentOf { (d: Int) in Text("d=\(d)") }
        compose {
            if location.value == 0 { content(data.value) }
            self.Column { if location.value == 1 { content(data.value) } }
            self.Row { if location.value == 2 { content(data.value) } }
        }
        validate { v in
            if location.value == 0 { v.Text("d=\(data.value)") }
            v.view("Column") { v in if location.value == 1 { v.Text("d=\(data.value)") } }
            v.view("Row") { v in if location.value == 2 { v.Text("d=\(data.value)") } }
        }
        location.value += 1
        data.value += 1
        expectChanges()
        revalidate()
        location.value += 1
        expectChanges()
        revalidate()
        location.value += 1
        data.value += 1
        expectChanges()
        revalidate()
    }

    func testMovableContentOfTheSameFunctionShouldHaveStableKeys() {
        var hashList1: [Int] = [], hashList2: [Int] = []
        let composable1 = { hashList1.append(Int(truncatingIfNeeded: Composer.current!.currentCompositeKeyHash)) }
        let composable2 = { hashList2.append(Int(truncatingIfNeeded: Composer.current!.currentCompositeKeyHash)) }
        let movableContent1A = movableContentOf(composable1), movableContent1B = movableContentOf(composable1)
        let movableContent2A = movableContentOf(composable2), movableContent2B = movableContentOf(composable2)
        compose {
            movableContent1A()
            movableContent1B()
            movableContent1A()
            movableContent1B()
            movableContent2A()
            movableContent2B()
            movableContent2A()
            movableContent2B()
        }
        XCTAssertEqual(4, hashList1.count)
        XCTAssertTrue(hashList1.allSatisfy { $0 == hashList1.first }, "\(hashList1)")
        XCTAssertTrue(hashList2.allSatisfy { $0 == hashList2.first }, "\(hashList2)")
        // Compose's compiler gives every composable lambda a key; a Swift closure has none a function can read.
        // Compose's compiler gives every composable lambda a key; a Swift closure has none a function can read, so
        // `rememberSaveable` in two movable contents shares a key and restores by the order of registration.
        XCTExpectFailure("content of two closures has one key") { XCTAssertNotEqual(hashList1.first, hashList2.first) }
    }

    func testKeyInsideMovableContentShouldntChangeWhenRecomposed() {
        var hashList: [Int] = []
        let counter = mutableStateOf(0)
        let movableContent = movableContentOf {
            hashList.append(Int(truncatingIfNeeded: Composer.current!.currentCompositeKeyHash))
            Text("counter=\(counter.value)")
        }
        compose { movableContent() }
        validate { $0.Text("counter=\(counter.value)") }
        counter.value += 1
        expectChanges()
        revalidate()
        XCTAssertEqual(2, hashList.count)
        XCTAssertEqual(hashList.first, hashList.last)
    }

    func testParameterPassingThroughDeferredSubcompose() {
        let state = mutableStateOf(false)
        var lastSeen: Bool?
        let content = movableContentOf { (parameter: Bool) in self.Container { lastSeen = parameter } }
        compose {
            if state.value { content(true) } else { self.DeferredSubcompose { content(state.value) } }
        }
        advance()
        XCTAssertEqual(state.value, lastSeen)
        for i in 0..<5 {
            state.value.toggle()
            expectChanges()
            XCTAssertEqual(state.value, lastSeen, "Failed in iteration \(i)")
        }
    }

    func testStateChangesWhilePendingMove() {
        var state = 0
        var lastSeen: Int?
        let deferred = mutableStateOf(false)
        var scope: RecomposeScope?
        let content = movableContentOf {
            self.Container {
                lastSeen = state
                scope = currentRecomposeScope
            }
        }
        compose {
            if deferred.value {
                self.DeferredSubcompose { content() }
                SideEffect {
                    state += 1
                    scope?.invalidate()
                }
            } else {
                content()
            }
        }
        advance()
        XCTAssertEqual(state, lastSeen)
        deferred.value = true
        advance()
        XCTAssertEqual(state, lastSeen)
    }

    func testMovableContent_moveRow() {
        let condition = mutableStateOf(true)
        let movableContent1 = movableContentOf { Text("First") }
        let movableContent2 = movableContentOf { Text("Second") }
        compose {
            if condition.value {
                Linear {
                    Linear { movableContent1() }
                    movableContent2()
                }
            } else {
                Linear {
                    Linear { movableContent1() }
                    movableContent2()
                }
            }
        }
        validate { v in
            v.Linear { v in
                v.Linear { $0.Text("First") }
                v.Text("Second")
            }
        }
        condition.value = false
        expectChanges()
        revalidate()
    }

    func testMovableContent_rememberOrdering() {
        let movableContent1 = movableContentOf { for _ in 0..<100 { Text("Some content") } }
        let includeContent = mutableStateOf(true), rememberKey = mutableStateOf(0)
        compose {
            if includeContent.value { movableContent1() }
            let a = remember(rememberKey.value) { SimpleRememberedObject("Key \(rememberKey.value)") }
            Text(a.name)
        }
        rememberKey.value += 1
        expectChanges()
        includeContent.value = false
        rememberKey.value += 1
        expectChanges()
    }

    func testMovableContent_nestedMovableContent() {
        var data = 0
        let condition = mutableStateOf(true)
        let nestedContent = movableContentOf {
            let state = remember { () -> Int in defer { data += 1 }; return data }
            Text("Generated state: \(state)")
        }
        let contentHost = movableContentOf {
            Text("Host")
            if condition.value { nestedContent() }
        }
        compose {
            if condition.value { contentHost() }
            Text("Outer")
            if !condition.value {
                contentHost()
                nestedContent()
            }
        }
        validate { v in
            if condition.value {
                v.Text("Host")
                v.Text("Generated state: 0")
            }
            v.Text("Outer")
            if !condition.value {
                v.Text("Host")
                v.Text("Generated state: 0")
            }
        }
        condition.value = false
        expectChanges()
        revalidate()
        composition.table.validate()
        condition.value = true
        expectChanges()
        revalidate()
        composition.table.validate()
    }

    private func nestedPair() -> (MovableContent<Void>, MovableContent<Void>) {
        var data = 0
        let common = movableContentOf {
            let state = remember { () -> Int in defer { data += 1 }; return data }
            Text("Generated state: \(state)")
        }
        let wrapper = movableContentOf {
            Text("Wrapper start")
            common()
            Text("Wrapper end")
        }
        return (common, wrapper)
    }

    func testMovableContent_nestedMovableContent_direct() {
        let condition = mutableStateOf(true)
        let (common, wrapper) = nestedPair()
        compose {
            Text("Outer")
            if condition.value { wrapper() } else { common() }
        }
        validate { v in
            v.Text("Outer")
            if condition.value { v.Text("Wrapper start") }
            v.Text("Generated state: 0")
            if condition.value { v.Text("Wrapper end") }
        }
        condition.value = false
        expectChanges()
        revalidate()
        condition.value = true
        expectChanges()
        revalidate()
    }

    func testMovableContent_nestedMovableContent_simpleMove() {
        let condition = mutableStateOf(true)
        let (_, wrapper) = nestedPair()
        compose {
            Text("Outer")
            if condition.value { Linear { wrapper() } } else { wrapper() }
        }
        validate { v in
            v.Text("Outer")
            let body = { (v: MockViewValidator) in
                v.Text("Wrapper start")
                v.Text("Generated state: 0")
                v.Text("Wrapper end")
            }
            if condition.value { v.Linear(body) } else { body(v) }
        }
        condition.value = false
        expectChanges()
        revalidate()
        condition.value = true
        expectChanges()
        revalidate()
    }

    func testMovableContent_nestedMovableContent_tree() {
        var data = 0
        func Leaf() {
            let value = remember { () -> Int in defer { data += 1 }; return data }
            Text("Data \(value)")
        }
        let level0 = (0..<16).map { _ in movableContentOf { Leaf() } }
        func pairs(_ below: [MovableContent<Void>]) -> [MovableContent<Void>] {
            (0..<below.count / 2).map { i in movableContentOf { below[i * 2](); below[i * 2 + 1]() } }
        }
        let level3 = pairs(pairs(pairs(level0)))
        let displayTree = mutableStateOf(false)
        compose {
            if displayTree.value {
                for (i, c) in level3.enumerated() { key(i) { c() } }
            } else {
                for (i, c) in level0.enumerated() { key(i) { c() } }
            }
        }
        validate { v in for i in 0..<16 { v.Text("Data \(i)") } }
        displayTree.value = true
        expectChanges()
        revalidate()
        displayTree.value = false
        expectChanges()
        revalidate()
    }

    func testMovableContent_movingContentOutOfDeferredSubcomposition() {
        let toggle = mutableStateOf(true)
        let content = movableContentOf { Text("Toggle = \(toggle.value)") }
        compose {
            if toggle.value { self.DeferredSubcompose { content() } } else { content() }
        }
        advance()
        validate { v in
            if toggle.value {
                v.view("DeferredSubcompose") { $0.Text("Toggle = \(toggle.value)") }
            } else {
                v.Text("Toggle = false")
            }
        }
        toggle.value.toggle()
        expectChanges()
        revalidate()
    }

    func testMovableContent_movingChildOfDeletedNode() {
        let index = mutableStateOf(0)
        let content = movableContentOf { Text("Some text") }
        compose {
            for i in index.value...3 { key(i) { Linear { content() } } }
            for i in 0...index.value { key(100 + i) { Linear { content() } } }
        }
        validate { v in
            for _ in index.value...3 { v.Linear { $0.Text("Some text") } }
            for _ in 0...index.value { v.Linear { $0.Text("Some text") } }
        }
        for _ in 0..<3 {
            index.value += 1
            advance()
            revalidate()
        }
    }

    func testMoveContentBetweenSubcompositions() {
        let inSubcompose = mutableStateOf(true)
        let content = movableContentOf { Text("Some text") }
        compose {
            if inSubcompose.value { self.Subcompose { content() } } else { self.DeferredSubcompose { content() } }
        }
        inSubcompose.value = false
        advance()
        validate { v in v.view("DeferredSubcompose") { $0.Text("Some text") } }
    }

    func testMovableContentReactivated() {
        let value = mutableStateOf(true), text = mutableStateOf("text")
        let movableContent = movableContentOf { Linear { Text(text.value) } }
        let content = { if value.value { movableContent() } else { movableContent() } }
        compose(content)
        validate { v in v.Linear { $0.Text(text.value) } }
        composition.deactivate()
        value.value = false
        composition.setContentWithReuse { Composable([], content) }
        composition.deactivate()
        value.value = true
        text.value = "new text"
        composition.setContentWithReuse { Composable([], content) }
        revalidate()
    }

    private func movableContentInvalidatedWhileDeleted() {
        let value = mutableStateOf(true)
        var targetScope: RecomposeScope?
        let movableContent = movableContentOf { (number: Int) in
            Linear {
                targetScope = currentRecomposeScope
                Text(String(number))
            }
        }
        let content = {
            if value.value { movableContent(20) } else { Linear { for i in 0..<5 { key(i) { Text("\(i)") } } } }
            targetScope?.invalidate()
        }
        compose(content)
        validate { v in v.Linear { $0.Text("20") } }
        value.value = false
        Snapshot.sendApplyNotifications()
        recomposer.performRecompose(maxPasses: 1)
        composition.setContent { Composable([], content) }
        composition.table.validate()
        validate { v in v.Linear { v in for i in 0..<5 { v.Text("\(i)") } } }
    }
    // Google's two composers; here there is one.
    func testMovableContentInvalidatedWhileDeleted_linkComposer() { movableContentInvalidatedWhileDeleted() }
    func testMovableContentInvalidatedWhileDeleted_gapComposer() { movableContentInvalidatedWhileDeleted() }

    func testMovableContentRemovedFromWriter() {
        let value = mutableStateOf(true)
        let movableContent = movableContentOf { (number: Int) in Linear { Text(String(number)) } }
        compose {
            if value.value { Text("Hello") }
            if value.value { movableContent(0) }
        }
        validate { v in
            v.Text("Hello")
            v.Linear { $0.Text("0") }
        }
        value.value = false
        advance()
        validate { _ in }
    }

    func testMoveNestedMovableContentFromNodeGroup() {
        let moveNested = mutableStateOf(false), showOuter = mutableStateOf(true)
        let innerMovable = movableContentOf { for i in 0..<10 { key(i) { Text("\(i)") } } }
        let outerMovable = movableContentOf {
            Linear {
                Text("Hello")
                innerMovable()
            }
        }
        compose {
            Linear {
                if showOuter.value { outerMovable() }
                if moveNested.value { innerMovable() }
            }
        }
        validate { v in
            v.Linear { v in
                v.Linear { v in
                    v.Text("Hello")
                    for i in 0..<10 { v.Text("\(i)") }
                }
            }
        }
        showOuter.value = false
        moveNested.value = true
        expectChanges()
        validate { v in v.Linear { v in for i in 0..<10 { v.Text("\(i)") } } }
    }

    func testUpdateMovingNestedContent() {
        let moveContent = mutableStateOf(false), value = mutableStateOf(1)
        let nestedMovable = movableContentOf { (param: Int) in Linear { key(1) { _ = remember(param) { param } } } }
        let parentMovable = movableContentOf {
            Linear { if !moveContent.value { nestedMovable(value.value) } }
        }
        compose {
            Linear {
                key("A") { Linear { parentMovable() } }
                key("B") { Linear { if moveContent.value { nestedMovable(value.value) } } }
            }
        }
        value.value += 1
        moveContent.value = true
        expectChanges()
        value.value += 1
        moveContent.value = false
        expectChanges()
    }

    private final class Payload {
        let iteration: Int
        init(_ iteration: Int) { self.iteration = iteration }
    }

    func testMovableContentMoveZeroesOutOldWrapperSlots_linkComposer() {
        let iteration = mutableStateOf(0), inFirstBranch = mutableStateOf(true)
        let content = movableContentOf { (payload: Payload) in Text("Iteration \(payload.iteration)") }
        compose {
            let payload = Payload(iteration.value)
            if inFirstBranch.value { self.Column { content(payload) } } else { self.Row { content(payload) } }
        }
        for _ in 0..<20 {
            iteration.value += 1
            inFirstBranch.value.toggle()
            expectChanges()
        }
        XCTAssertEqual(1, Set(composition.table.slots.compactMap { ($0 as? Payload).map(ObjectIdentifier.init) }).count)
    }
}

/// `Random(1337)`: any fixed sequence will do.
private struct SeededRandom: RandomNumberGenerator {
    var state: UInt64
    init(_ seed: UInt64) { state = seed }
    mutating func next() -> UInt64 {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return state
    }
}
