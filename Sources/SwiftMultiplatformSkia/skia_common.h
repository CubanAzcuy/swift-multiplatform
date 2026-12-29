/*
 * Copyright 2026 The Android Open Source Project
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
// Modified for SwiftMultiplatform: what the two halves of the Skia player share.
#pragma once
#include <cmath>
#include <cstring>
#include <map>
#include <memory>
#include <mutex>
#include <string>
#include <vector>

#include "include/SwiftMultiplatformSkia.h"
#include "include/core/SkBitmap.h"
#include "include/core/SkCanvas.h"
#include "include/core/SkColorSpace.h"
#include "include/core/SkData.h"
#include "include/core/SkImage.h"
#include "include/core/SkPaint.h"
#include "include/core/SkPath.h"
#include "include/core/SkPathBuilder.h"
#include "include/core/SkRRect.h"
#include "include/core/SkPathEffect.h"
#include "include/core/SkShader.h"
#include "include/effects/SkRuntimeEffect.h"

namespace sc {
inline float f(int32_t w) { float v; std::memcpy(&v, &w, 4); return v; }
// Draws the text `id` with its top left at (x, y).
// `look`: the whole text's shader, stroke and path effect (AndroidTextPaint's setBrush and setDrawStyle); its places count from the text's corner.
void paintText(SkCanvas *canvas, int32_t id, float x, float y, SkColor color, SkBlendMode blend, const SkPaint *look = nullptr);
void freeText(int32_t id);
sk_sp<SkImage> image(int32_t id);
int32_t keepImage(const SkBitmap &bitmap);      // its number
// Brushes as shaders (shaders.cpp). `gradientShader`: a command 20; `brushShader`: any brush's words, `more` applied after its own matrix.
sk_sp<SkShader> gradientShader(const int32_t *c);
sk_sp<SkShader> brushShader(const int32_t *c, const SkMatrix &more);
// An app's own shader: the words after a command 42 and its length. It is found again by its number, for a text's spans.
sk_sp<SkShader> runtimeShader(const int32_t *c);
std::unique_ptr<SkRuntimeShaderBuilder> runtimeBuilder(const int32_t *c);
sk_sp<SkShader> madeShader(int32_t id);
void freeShader(int32_t id);
// Reads a path effect at `at` and leaves it after its words (play.cpp).
sk_sp<SkPathEffect> readPathEffect(const int32_t *c, size_t &at);
void drawRoots(sc_player *player, SkCanvas *canvas, SkColor background);
void playInto(SkCanvas *canvas, const int32_t *words, int32_t count);
// A layer of the player with its top left at (x, y): what a blur draws again.
void drawLayerAt(sc_player *player, SkCanvas *canvas, int32_t layer, float x, float y);
// Haze (haze.cpp): the words after a command 26, and after a 27.
// True when it is computed smaller than it is shown, which takes a surface from the canvas it is played on.
bool drawHaze(sc_player *player, SkCanvas *canvas, const int32_t *words, size_t count);
void drawHazeRim(SkCanvas *canvas, const int32_t *words);
// A layer's progressive blur (haze.cpp): the words after its effect command 3 and their count.
sk_sp<SkImageFilter> progressiveLayerBlur(const int32_t *words, sk_sp<SkImageFilter> input);
}
