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
// Modified for SwiftMultiplatform: translated to Swift.
#if canImport(UIKit) || os(Android) || os(Linux)

extension VisualTransformation {
    /// `filter`, with an OffsetMapping that may not point outside either text.
    func filterWithValidation(_ text: AnnotatedString) -> TransformedText {
        let delegate = filter(text)
        delegate.throwIfNotValidTransform(text.length)
        return TransformedText(delegate.text, ValidatingOffsetMapping(delegate: delegate.offsetMapping, originalLength: text.length,
                                                                      transformedLength: delegate.text.length))
    }
}

extension TransformedText {
    func throwIfNotValidTransform(_ originalLength: Int, limit: Int = 100) {
        let transformedLength = text.length
        let mapping = ValidatingOffsetMapping(delegate: offsetMapping, originalLength: originalLength, transformedLength: transformedLength)
        for offset in 0..<min(originalLength, limit) { _ = mapping.originalToTransformed(offset) }
        _ = mapping.originalToTransformed(originalLength)
        for offset in 0..<min(transformedLength, limit) { _ = mapping.transformedToOriginal(offset) }
        _ = mapping.transformedToOriginal(transformedLength)
    }
}

private struct ValidatingOffsetMapping: OffsetMapping {
    let delegate: OffsetMapping, originalLength: Int, transformedLength: Int

    func originalToTransformed(_ offset: Int) -> Int {
        let transformed = delegate.originalToTransformed(offset)
        if offset >= 0 && offset <= originalLength {
            precondition(transformed >= 0 && transformed <= transformedLength, "OffsetMapping.originalToTransformed returned invalid mapping: "
                         + "\(offset) -> \(transformed) is not in range of transformed text [0, \(transformedLength)]")
        }
        return transformed
    }
    func transformedToOriginal(_ offset: Int) -> Int {
        let original = delegate.transformedToOriginal(offset)
        if offset >= 0 && offset <= transformedLength {
            precondition(original >= 0 && original <= originalLength, "OffsetMapping.transformedToOriginal returned invalid mapping: "
                         + "\(offset) -> \(original) is not in range of original text [0, \(originalLength)]")
        }
        return original
    }
}
#endif
