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
// Modified for SwiftMultiplatform: translated to Swift.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

enum TextEditType { case Insert, Delete, Replace }
enum TextDeleteType { case Start, End, Inner, NotByUser }
enum TextFieldEditUndoBehavior { case MergeIfPossible, ClearHistory, NeverMerge }

/// One change of the text: what stood at `index`, what stands there now, and the selection around it.
struct TextUndoOperation {
    let index: Int, preText: String, postText: String
    let preSelection: TextRange, postSelection: TextRange
    var timeInMillis = Int(CACurrentMediaTime() * 1000)
    var canMerge = true

    var textEditType: TextEditType {
        precondition(!preText.isEmpty || !postText.isEmpty, "Either pre or post text must not be empty")
        return preText.isEmpty ? .Insert : postText.isEmpty ? .Delete : .Replace
    }
    var deletionType: TextDeleteType {
        if textEditType != .Delete { return .NotByUser }
        if !postSelection.collapsed { return .NotByUser }
        if preSelection.collapsed { return preSelection.start > postSelection.start ? .Start : .End }
        if preSelection.start == postSelection.start && preSelection.start == index { return .Inner }
        return .NotByUser
    }

    /// TextUndoOperation.Saver.
    var saved: [Any] { [index, preText, postText, preSelection.start, preSelection.end, postSelection.start, postSelection.end, timeInMillis, canMerge ? 1 : 0] }
    init?(saved: Any) {
        guard let a = saved as? [Any], a.count == 9, let index = a[0] as? Int, let pre = a[1] as? String, let post = a[2] as? String,
              let s0 = a[3] as? Int, let s1 = a[4] as? Int, let s2 = a[5] as? Int, let s3 = a[6] as? Int, let time = a[7] as? Int,
              !pre.isEmpty || !post.isEmpty else { return nil }
        self.init(index: index, preText: pre, postText: post, preSelection: TextRange(s0, s1), postSelection: TextRange(s2, s3),
                  timeInMillis: time, canMerge: a[8] as? Int != 0)
    }
    init(index: Int, preText: String, postText: String, preSelection: TextRange, postSelection: TextRange,
         timeInMillis: Int = Int(CACurrentMediaTime() * 1000), canMerge: Bool = true) {
        self.index = index; self.preText = preText; self.postText = postText
        self.preSelection = preSelection; self.postSelection = postSelection
        self.timeInMillis = timeInMillis; self.canMerge = canMerge
    }
}
#endif
