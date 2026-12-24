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

// compose/runtime/runtime-retain: values that outlive their call's time in the composition.

/// `remember` for a value that comes back when its call does, if the current `LocalRetainedValuesStore` keeps it meanwhile: a page
/// under another one, for example. Made anew when a key changes; the one before is then retired. Objects that hold something have to
/// be `RetainObserver`s to hear when they are gone for good. Never retain what belongs to a screen or an activity.
public func retain<T>(_ keys: AnyHashable..., file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, calculation: () -> T) -> T {
    retainImpl(keys, file, line, column, calculation)
}

func retainImpl<T>(_ keys: [AnyHashable], _ file: StaticString, _ line: UInt, _ column: UInt, _ calculation: () -> T) -> T {
    let c = composer(), site = siteKey(file, line, column), store = LocalRetainedValuesStore.current
    let key = AnyHashable(RetainKeys(keys: keys, positionalKey: c.currentCompositeKeyHash &* 31 &+ site, type: ObjectIdentifier(T.self)))
    let holder = c.rememberImpl(site, keys: [key]) {
        let kept = store.consumeExitedValueOrDefault(key: key, defaultValue: RetainedValuesStoreMissingValue)
        if (kept as AnyObject?) !== RetainedValuesStoreMissingValue { return RetainedValueHolder(key: key, value: kept, owner: store, isNewlyRetained: false) }
        return RetainedValueHolder(key: key, value: calculation(), owner: store, isNewlyRetained: true)
    }
    // Another store from now on; the value stays.
    if holder.owner !== store { SideEffect { holder.readopt(under: store) } }
    return holder.value as! T
}

private final class Missing {}
nonisolated(unsafe) private let RetainedValuesStoreMissingValue: AnyObject = Missing()

/// Which `retain` a value belongs to: its place, its keys and its type.
private struct RetainKeys: Hashable { let keys: [AnyHashable], positionalKey: Int, type: ObjectIdentifier }
