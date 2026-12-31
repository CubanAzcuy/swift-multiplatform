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
// Modified for SwiftMultiplatform: translated to Swift. A final class instead of an interface and its one implementation. The scaffold also follows the directive (rotation, resize) without waiting for a navigation.
#if canImport(UIKit) || os(Android) || os(Linux)
import SwiftMultiplatform
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
import SwiftMultiplatformRuntime

/// Which pane is current, the history behind it, and the scaffold state that follows.
public final class ThreePaneScaffoldNavigator<T: Hashable> {
    public typealias Item = ThreePaneScaffoldDestinationItem<T>

    let destinationHistory: SnapshotStateList<Item>
    private let directiveState: MutableState<PaneScaffoldDirective>
    private let strategiesState: MutableState<ThreePaneScaffoldAdaptStrategies>
    private let historyAwareState: MutableState<Bool>
    /// Must be animated whenever the history changes, to stay in step.
    private lazy var mutableScaffoldState = MutableThreePaneScaffoldState(scaffoldValue)
    public var scaffoldState: any ThreePaneScaffoldState { mutableScaffoldState }
    var state: MutableThreePaneScaffoldState { mutableScaffoldState }

    public init(initialDestinationHistory: [Item], initialScaffoldDirective: PaneScaffoldDirective,
                initialAdaptStrategies: ThreePaneScaffoldAdaptStrategies, initialIsDestinationHistoryAware: Bool = true) {
        destinationHistory = SnapshotStateList(initialDestinationHistory)
        directiveState = mutableStateOf(initialScaffoldDirective)
        strategiesState = mutableStateOf(initialAdaptStrategies)
        historyAwareState = mutableStateOf(initialIsDestinationHistoryAware)
        _ = mutableScaffoldState
    }

    public var scaffoldDirective: PaneScaffoldDirective {
        get { directiveState.value }
        set { if directiveState.untrackedValue != newValue { directiveState.value = newValue } }
    }
    public var adaptStrategies: ThreePaneScaffoldAdaptStrategies {
        get { strategiesState.value }
        set { if strategiesState.untrackedValue != newValue { strategiesState.value = newValue } }
    }
    public var isDestinationHistoryAware: Bool {
        get { historyAwareState.value }
        set { if historyAwareState.untrackedValue != newValue { historyAwareState.value = newValue } }
    }
    public var currentDestination: Item? { destinationHistory.values.last }
    public var scaffoldValue: ThreePaneScaffoldValue { derivedScaffoldValue.value }
    private lazy var derivedScaffoldValue = derivedStateOf { [unowned self] in calculateScaffoldValue(destinationHistory.values.count - 1) }

    public func peekPreviousScaffoldValue(_ backNavigationBehavior: BackNavigationBehavior = .PopUntilScaffoldValueChange) -> ThreePaneScaffoldValue {
        let index = getPreviousDestinationIndex(backNavigationBehavior)
        return index == -1 ? scaffoldValue : calculateScaffoldValue(index)
    }

    @MainActor public func navigateTo(_ pane: ThreePaneScaffoldRole, contentKey: T? = nil) async {
        destinationHistory.append(Item(pane: pane, contentKey: contentKey))
        await animateStateToCurrentScaffoldValue()
    }

    public func canNavigateBack(_ backNavigationBehavior: BackNavigationBehavior = .PopUntilScaffoldValueChange) -> Bool {
        getPreviousDestinationIndex(backNavigationBehavior) >= 0
    }

    @discardableResult
    @MainActor public func navigateBack(_ backNavigationBehavior: BackNavigationBehavior = .PopUntilScaffoldValueChange) async -> Bool {
        let previous = getPreviousDestinationIndex(backNavigationBehavior)
        if previous < 0 {
            destinationHistory.removeAll()
            await animateStateToCurrentScaffoldValue()
            return false
        }
        destinationHistory.replaceAll(Array(destinationHistory.values.prefix(previous + 1)))
        await animateStateToCurrentScaffoldValue()
        return true
    }

    @MainActor public func seekBack(_ backNavigationBehavior: BackNavigationBehavior = .PopUntilScaffoldValueChange, fraction: Float = 1) async {
        if fraction == 0 {
            await animateStateToCurrentScaffoldValue()
        } else {
            await state.seekTo(fraction: fraction, targetState: peekPreviousScaffoldValue(backNavigationBehavior), isPredictiveBackInProgress: true)
        }
    }

    @MainActor private func animateStateToCurrentScaffoldValue() async { await state.animateTo(scaffoldValue) }

    private func getPreviousDestinationIndex(_ behavior: BackNavigationBehavior) -> Int {
        let history = destinationHistory.values
        if history.count <= 1 { return -1 }
        let earlier = stride(from: history.count - 2, through: 0, by: -1)
        switch behavior {
        case .PopLatest: return history.count - 2
        case .PopUntilScaffoldValueChange:
            for i in earlier where calculateScaffoldValue(i) != scaffoldValue { return i }
        case .PopUntilCurrentDestinationChange:
            for i in earlier where history[i].pane != history.last?.pane { return i }
        case .PopUntilContentChange:
            for i in earlier {
                if history[i].contentKey != history.last?.contentKey { return i }
                // A scaffold value change also counts as a content change.
                if calculateScaffoldValue(i) != scaffoldValue { return i }
            }
        default: break
        }
        return -1
    }

    private func calculateScaffoldValue(_ destinationIndex: Int) -> ThreePaneScaffoldValue {
        let directive = scaffoldDirective, history = destinationHistory.values
        let destinations: [Item] = destinationIndex < 0 ? []
            : isDestinationHistoryAware ? Array(history.prefix(destinationIndex + 1)) : [history[destinationIndex]]
        return calculateThreePaneScaffoldValue(maxHorizontalPartitions: directive.maxHorizontalPartitions, adaptStrategies: adaptStrategies,
                                               destinationHistory: destinations, maxVerticalPartitions: directive.maxVerticalPartitions)
    }

    private static var codableKey: String { "codable" }
    private static func encoded<E: Encodable>(_ key: E) -> Data? { try? DefaultSaveableCodec().encode([key]) }
    private static func decoded(_ saved: Any) -> T? {
        guard let bytes = (saved as? [String: Any])?[codableKey] as? Data, let type = T.self as? any Decodable.Type else { return nil }
        func decode<D: Decodable>(_: D.Type) -> T? { (try? DefaultSaveableCodec().decode([D].self, from: bytes))?.first as? T }
        return decode(type)
    }

    /// The history as saved values. A content key is kept when it is a plain value (a number, string or Bool) or `Codable`.
    static func saver(_ directive: PaneScaffoldDirective, _ strategies: ThreePaneScaffoldAdaptStrategies,
                      _ historyAware: Bool) -> Saver<ThreePaneScaffoldNavigator<T>, [Any]> {
        listSaver(
            save: { navigator in
                navigator.destinationHistory.values.map { item -> Any in
                    var saved: [Any] = [item.pane.rawValue]
                    if let key = item.contentKey {
                        if key is Int || key is String || key is Double || key is Bool { saved.append(key) }
                        else if let bytes = (key as? any Encodable).flatMap({ encoded($0) }) { saved.append([codableKey: bytes]) }
                    }
                    return saved
                }
            },
            restore: { list in
                let history = list.compactMap { entry -> Item? in
                    guard let entry = entry as? [Any], let raw = entry.first as? Int, let pane = ThreePaneScaffoldRole(rawValue: raw) else { return nil }
                    return Item(pane: pane, contentKey: entry.count > 1 ? entry[1] as? T ?? decoded(entry[1]) : nil)
                }
                return ThreePaneScaffoldNavigator<T>(initialDestinationHistory: history, initialScaffoldDirective: directive,
                                                     initialAdaptStrategies: strategies, initialIsDestinationHistoryAware: historyAware)
            })
    }
}

public func rememberListDetailPaneScaffoldNavigator<T: Hashable>(
    _ type: T.Type = T.self,
    scaffoldDirective: PaneScaffoldDirective? = nil,
    adaptStrategies: ThreePaneScaffoldAdaptStrategies = ListDetailPaneScaffoldDefaults.adaptStrategies(),
    isDestinationHistoryAware: Bool = true,
    initialDestinationHistory: [ThreePaneScaffoldDestinationItem<T>]? = nil,
    file: StaticString = #fileID, line: UInt = #line, column: UInt = #column
) -> ThreePaneScaffoldNavigator<T> {
    rememberThreePaneScaffoldNavigator(scaffoldDirective ?? calculatePaneScaffoldDirective(currentWindowAdaptiveInfoV2()), adaptStrategies,
                                       isDestinationHistoryAware,
                                       initialDestinationHistory ?? [.init(pane: ListDetailPaneScaffoldRole.List)],
                                       file: file, line: line, column: column)
}

public func rememberSupportingPaneScaffoldNavigator<T: Hashable>(
    _ type: T.Type = T.self,
    scaffoldDirective: PaneScaffoldDirective? = nil,
    adaptStrategies: ThreePaneScaffoldAdaptStrategies = SupportingPaneScaffoldDefaults.adaptStrategies(),
    isDestinationHistoryAware: Bool = true,
    initialDestinationHistory: [ThreePaneScaffoldDestinationItem<T>]? = nil,
    file: StaticString = #fileID, line: UInt = #line, column: UInt = #column
) -> ThreePaneScaffoldNavigator<T> {
    rememberThreePaneScaffoldNavigator(scaffoldDirective ?? calculatePaneScaffoldDirective(currentWindowAdaptiveInfoV2()), adaptStrategies,
                                       isDestinationHistoryAware,
                                       initialDestinationHistory ?? [.init(pane: SupportingPaneScaffoldRole.Main)],
                                       file: file, line: line, column: column)
}

func rememberThreePaneScaffoldNavigator<T: Hashable>(
    _ scaffoldDirective: PaneScaffoldDirective, _ adaptStrategies: ThreePaneScaffoldAdaptStrategies, _ isDestinationHistoryAware: Bool,
    _ initialDestinationHistory: [ThreePaneScaffoldDestinationItem<T>], file: StaticString, line: UInt, column: UInt
) -> ThreePaneScaffoldNavigator<T> {
    let navigator = rememberSaveable(saver: ThreePaneScaffoldNavigator<T>.saver(scaffoldDirective, adaptStrategies, isDestinationHistoryAware),
                                     file: file, line: line, column: column) {
        ThreePaneScaffoldNavigator<T>(initialDestinationHistory: initialDestinationHistory, initialScaffoldDirective: scaffoldDirective,
                                      initialAdaptStrategies: adaptStrategies, initialIsDestinationHistoryAware: isDestinationHistoryAware)
    }
    navigator.scaffoldDirective = scaffoldDirective
    navigator.adaptStrategies = adaptStrategies
    navigator.isDestinationHistoryAware = isDestinationHistoryAware
    // A rotated or resized window changes the directive: follow it now, not at the next navigation.
    let shape = "\(scaffoldDirective) \(adaptStrategies)"
    LaunchedEffect(AnyHashable(shape), file: file, line: line, column: column) { _ in
        if navigator.state.targetState != navigator.scaffoldValue { await navigator.state.animateTo(navigator.scaffoldValue) }
    }
    return navigator
}
#endif
