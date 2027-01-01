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
// Modified for SwiftMultiplatform: the C face of the Skia player for Linux, what Bridge.kt and ComposeView.android.kt are on Android.
#pragma once
#include <stdbool.h>
#include <stdint.h>
#ifdef __cplusplus
extern "C" {
#endif

// The frame list. A player keeps the layers of one window; all of its calls come from one thread, whichever that is.
typedef struct sc_player sc_player;
sc_player *sc_player_new(void);
void sc_player_free(sc_player *player);
// The window's width in pixels and its density, for the light that casts the shadows.
void sc_player_window(sc_player *player, float width, float density);
void sc_play(sc_player *player, const int32_t *words, int32_t count);
// A picture of what a layer drew in the last frame, for GraphicsLayer.toImageBitmap: its number, or 0 when no window has the layer.
int32_t sc_layer_image(int32_t layer, int32_t width, int32_t height);
// The picture of a drag, over everything, with its middle at a place in pixels; 0 takes it away. It is kept until then.
void sc_player_drag(sc_player *player, int32_t image);
void sc_player_drag_at(sc_player *player, float x, float y);
/// The same picture as red, green, blue, alpha bytes; `out` holds width * height * 4.
bool sc_render_rgba(sc_player *player, int32_t width, int32_t height, uint8_t *out);
// Draws the roots of the last frame on a new white surface and writes it as a PNG; false when the file can't be written.
bool sc_render_png(sc_player *player, int32_t width, int32_t height, const char *path);
// The colour (ARGB) of one pixel of what sc_render_png would write. For tests.
uint32_t sc_render_pixel(sc_player *player, int32_t width, int32_t height, int32_t x, int32_t y);
// The glass shader's text and its rim's (GlassShaders.swift), before the first frame that has glass.
void sc_glass_shaders(const char *glass, const char *rim);
// How many pixels blur and glass have filtered since the program began. For tests.
int64_t sc_haze_filtered_pixels(void);
// How many times they have filtered: a picture may be drawn more than once.
int64_t sc_haze_filters(void);
// The pixels of the latest one: the first pictures may be drawn before the input is made smaller.
int64_t sc_haze_last_filtered(void);

// Text. Offsets count UTF-16 units, sizes are pixels, and `size`, `letter_spacing` and span sizes already have the font scale in them.
// Ascent and descent in whole pixels of the default font that is really there, read from the font itself. For tests.
float sc_font_line_height(float size);
void sc_font_face(int32_t code, const char *spec);
// The family tried first for text with none of its own, the desktop's interface font; "" for the usual ones.
void sc_font_default(const char *family);
// Whether a family of this name is installed, or one that fontconfig puts in its place under the same name.
bool sc_font_has(const char *family);
// `spans` has nine words each, as Kotlin's styled(); `extra` is what Bridge.kt's Extra reads. Returns the paragraph's number.
int32_t sc_text_measure(const uint16_t *text, int32_t length, float size, int32_t weight, bool italic, int32_t width, int32_t max_lines, bool ellipsis,
                        int32_t face, const int32_t *spans, int32_t span_count, int32_t min_width, float letter_spacing, float line_height, int32_t look, float font_scale,
                        const int32_t *extra, int32_t extra_count);
// Five numbers for each inline content, in the order given: shown (0 when cut off), left, top, right, bottom. Returns how many.
int32_t sc_text_placeholders(int32_t id, float *out, int32_t capacity);
// Fills width, whether it was cut, and eight numbers for each line (left, width, top, baseline, bottom, start, end, flags: 1 ellipsized,
// 2 right to left). Returns the number of lines.
int32_t sc_text_lines(int32_t id, float *width, bool *cut, float *lines, int32_t capacity);
float sc_text_query(int32_t id, int32_t what, int32_t a, float x);
// Three numbers for each rectangle: line, left, right. Returns how many.
int32_t sc_text_selection(int32_t id, int32_t start, int32_t end, float *out, int32_t capacity);

// Texts and images may be used from any thread.

// Images. Colours are 0xAARRGGBB, not multiplied by the transparency. 0 means it can't be made.
int32_t sc_image_create(int32_t width, int32_t height, int32_t config, bool alpha, const int32_t *pixels);
int32_t sc_image_from_bytes(const void *rgba, int32_t width, int32_t height, bool f16, bool alpha, bool p3);
void sc_image_free(int32_t id);
void sc_image_read(int32_t id, int32_t x, int32_t y, int32_t width, int32_t height, int32_t *out);
// `bytes`, or the file at `path`. `fit` as in Kotlin's decode. `out` gets width, height and look (config, 8 for transparency).
int32_t sc_image_decode(const uint8_t *bytes, int32_t count, const char *path, int32_t width, int32_t height, int32_t fit, int32_t *out);
void sc_image_draw(int32_t id, const int32_t *words, int32_t count);

// android.graphics.Path.op: fill type, then verbs and points; -1 when Skia can't. Returns the number of floats.
int32_t sc_path_op(const float *a, int32_t a_count, const float *b, int32_t b_count, int32_t op, float tolerance, float *out, int32_t capacity);

#ifdef __cplusplus
}
#endif

#include "ComposeWindow.h"
