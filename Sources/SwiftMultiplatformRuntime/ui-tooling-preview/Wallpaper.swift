/*
 * Copyright 2022 The Android Open Source Project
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

/// Wallpapers available to be used in a preview. Stored only: nothing draws dynamic colours from them yet.
public enum Wallpapers {
    /// Default value, representing dynamic theming not enabled.
    public static let NONE = -1
    /// Example wallpaper whose dominant colour is red.
    public static let RED_DOMINATED_EXAMPLE = 0
    /// Example wallpaper whose dominant colour is green.
    public static let GREEN_DOMINATED_EXAMPLE = 1
    /// Example wallpaper whose dominant colour is blue.
    public static let BLUE_DOMINATED_EXAMPLE = 2
    /// Example wallpaper whose dominant colour is yellow.
    public static let YELLOW_DOMINATED_EXAMPLE = 3
}
