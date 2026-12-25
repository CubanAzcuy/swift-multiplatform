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
#if os(Android)
import Android
#elseif canImport(os)
import os
#endif

/// Says what went wrong where the system's log is read.
func logError(_ message: String, _ error: Error) {
#if os(Android)
    typealias Write = @convention(c) (Int32, UnsafePointer<CChar>, UnsafePointer<CChar>) -> Int32
    guard let symbol = dlsym(dlopen("liblog.so", RTLD_NOW), "__android_log_write") else { return }
    _ = unsafeBitCast(symbol, to: Write.self)(6 /* ANDROID_LOG_ERROR */, "ComposeInternal", "\(message) \(error)")
#elseif canImport(os)
    os_log("%{public}s %{public}s", log: OSLog(subsystem: "SwiftMultiplatform", category: "ComposeInternal"), type: .error,
           message, String(describing: error))
#else
    print("ComposeInternal: \(message) \(error)")
#endif
}
