/*
 * Copyright 2022 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 *
 * Modified for SwiftMultiplatform: translated to Swift.
 */

/// A lookup table for non-linear font scaling: converts font sizes given in sp dimensions to dp.
public protocol FontScaleConverter: AnyObject {
    func convertSpToDp(_ sp: Float) -> Float
    func convertDpToSp(_ dp: Float) -> Float
}
