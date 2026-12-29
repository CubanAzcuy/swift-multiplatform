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
// Modified for SwiftMultiplatform: ComposeView.android.kt's replay() and play() with Skia. A layer is Skiko's RenderNode (node/), as in
// Compose Multiplatform. A player reads only the list, its own nodes and the thread-safe texts and images, so it can live on
// a thread of its own. Ripples aren't drawn yet; haze is in haze.cpp.
#include "skia_common.h"

#include "include/core/SkBlurTypes.h"
#include "include/core/SkColorSpace.h"
#include "include/core/SkColorFilter.h"
#include "include/core/SkVertices.h"
#include "include/core/SkMaskFilter.h"
#include "include/core/SkPoint3.h"
#include "include/core/SkShader.h"
#include "include/core/SkStream.h"
#include "include/core/SkSurface.h"
#include "include/core/SkPathEffect.h"
#include "include/effects/Sk1DPathEffect.h"
#include "include/effects/SkCornerPathEffect.h"
#include "include/effects/SkDashPathEffect.h"
#include "include/effects/SkGradientShader.h"
#include "include/core/SkPathUtils.h"
#include "include/pathops/SkPathOps.h"
#include "include/effects/SkImageFilters.h"
#include "include/encode/SkPngEncoder.h"
#include "node/RenderNode.h"
#include "node/RenderNodeContext.h"

using sc::f;
using skiko::node::RenderNode;
using skiko::node::RenderNodeContext;

struct sc_player {
    sk_sp<RenderNodeContext> context = sk_make_sp<RenderNodeContext>(false, true);
    struct Layer {
        sk_sp<RenderNode> node; int32_t props[22] = {}; std::vector<int32_t> effect, commands; bool offscreen = false, modulate = false;
        float ol = 0, ot = 0, orr = 0, ob = 0; int32_t blend = -1; sk_sp<SkColorFilter> filter;      // outsets and the layer paint
    };
    std::map<int32_t, Layer> layers;
    std::map<int32_t, sk_sp<SkImage>> pictures;      // vector images, drawn once
    std::vector<int32_t> roots;
    sk_sp<SkImage> dragged; float dragX = 0, dragY = 0;      // the picture of a drag, and where its middle is
    SkPath free;                                      // the free-form outline of the layer that comes next in the list
    float density = 1;
    bool live = false;                                // what is being recorded draws into surfaces of its own

    Layer &layer(int32_t id) {
        Layer &l = layers[id];
        if (!l.node) l.node = sk_make_sp<RenderNode>(context);
        return l;
    }
    const sk_sp<RenderNode> &node(int32_t id) { return layer(id).node; }
};

namespace {
// Reads a path of `c[at]` words that follow; returns the index after them.
size_t readPath(const int32_t *c, size_t at, SkPathBuilder &path) {
    size_t end = at + 1 + c[at], i = at + 1;
    auto g = [&](size_t k) { return f(c[k]); };
    while (i < end) switch (c[i]) {
        case 0: path.moveTo(g(i + 1), g(i + 2)); i += 3; break;
        case 1: path.lineTo(g(i + 1), g(i + 2)); i += 3; break;
        case 2: path.quadTo(g(i + 1), g(i + 2), g(i + 3), g(i + 4)); i += 5; break;
        case 3: path.cubicTo(g(i + 1), g(i + 2), g(i + 3), g(i + 4), g(i + 5), g(i + 6)); i += 7; break;
        case 5: {
            SkVector radii[4];
            for (int k = 0; k < 4; k++) radii[k] = {g(i + 5 + k), g(i + 5 + k)};
            SkRRect r; r.setRectRadii(SkRect::MakeLTRB(g(i + 1), g(i + 2), g(i + 3), g(i + 4)), radii);
            path.addRRect(r, SkPathDirection::kCCW); i += 9; break;
        }
        default: path.close(); i += 1;
    }
    return end;
}

}  // namespace

namespace sc {
// Reads a path effect at `at` and leaves it after its words.
sk_sp<SkPathEffect> readPathEffect(const int32_t *c, size_t &at) {
    size_t i = at;
    switch (c[i]) {
        case 1: {
            int n = c[i + 1]; std::vector<SkScalar> v(n);
            for (int k = 0; k < n; k++) v[k] = f(c[i + 3 + k]);
            at = i + 3 + n; return SkDashPathEffect::Make(SkSpan<const SkScalar>(v.data(), v.size()), f(c[i + 2]));
        }
        case 2: at = i + 2; return SkCornerPathEffect::Make(f(c[i + 1]));
        case 3: { at = i + 1; auto outer = sc::readPathEffect(c, at); auto inner = sc::readPathEffect(c, at); return SkPathEffect::MakeCompose(outer, inner); }
        default: {
            SkPathBuilder p; at = readPath(c, i + 4, p);
            auto style = c[i + 3] == 0 ? SkPath1DPathEffect::kTranslate_Style : c[i + 3] == 1 ? SkPath1DPathEffect::kRotate_Style : SkPath1DPathEffect::kMorph_Style;
            return SkPath1DPathEffect::Make(p.detach(), f(c[i + 1]), f(c[i + 2]), style);
        }
    }
}
}

namespace {
// A rectangle with four radii from the list; a negative one cuts the corner off.
SkPath corners(float w, float h, const int32_t *r) {
    float a = f(r[0]), b = f(r[1]), d = f(r[2]), e = f(r[3]);
    SkPathBuilder p;
    if (std::min({a, b, d, e}) >= 0) {
        SkVector radii[4] = {{a, a}, {b, b}, {d, d}, {e, e}};
        SkRRect rr; rr.setRectRadii(SkRect::MakeWH(w, h), radii);
        p.addRRect(rr, SkPathDirection::kCCW);
    } else {
        p.moveTo(0, -a); p.lineTo(-a, 0); p.lineTo(w + b, 0); p.lineTo(w, -b); p.lineTo(w, h + d); p.lineTo(w + d, h); p.lineTo(-e, h); p.lineTo(0, h + e); p.close();
    }
    return p.detach();
}

void play(sc_player &player, SkCanvas *canvas, const int32_t *c, size_t n) {
    size_t i = 0;
    auto g = [&](size_t k) { return f(c[k]); };
    SkPaint paint; paint.setAntiAlias(true); paint.setDither(true);
    bool smooth = true;
    SkMatrix shaderMatrix = SkMatrix::I();
    float shrink = 0;
    bool textStyled = false; float textStroke = -1; int32_t textCap = 0;
    SkBlendMode blend = SkBlendMode::kSrcOver;
    SkColor4f wide{0, 0, 0, 0}; bool isWide = false;     // command 41: the next shape's colour where sRGB doesn't hold it
    auto coloured = [&](int32_t argb, float stroke) {
        if (isWide) paint.setColor4f(wide, SkColorSpace::MakeSRGB().get()); else paint.setColor((SkColor)argb);
        isWide = false;
        paint.setStyle(stroke >= 0 ? SkPaint::kStroke_Style : SkPaint::kFill_Style);
        if (stroke >= 0) paint.setStrokeWidth(stroke);
    };
    auto cap = [](int32_t k) { return k == 1 ? SkPaint::kRound_Cap : k == 2 ? SkPaint::kSquare_Cap : SkPaint::kButt_Cap; };
    while (i < n) switch (c[i]) {
        case 10: {
            float r = g(i + 5), stroke = g(i + 6);
            SkRect box = SkRect::MakeLTRB(g(i + 1), g(i + 2), g(i + 3), g(i + 4));
            coloured(c[i + 8], stroke > 0 ? stroke : -1);
            if (stroke > 0) box.inset(stroke / 2, stroke / 2);
            float rad = stroke > 0 ? std::max(r - stroke / 2, 0.0f) : r;
            if (r > 0) canvas->drawRoundRect(box, rad, rad, paint); else canvas->drawRect(box, paint);
            paint.setShader(nullptr); i += 9; break;
        }
        case 11: canvas->drawDrawable(player.node(c[i + 1]).get()); i += 2; break;
        case 12: i += 4; break;                        // an Android view
        case 26: if (i + 2 > n || c[i + 1] < 0 || 2 + (size_t)c[i + 1] > n - i) return; if (sc::drawHaze(&player, canvas, c + i + 2, c[i + 1])) player.live = true; i += 2 + c[i + 1]; break;
        case 27: sc::drawHazeRim(canvas, c + i + 2); i += 2 + c[i + 1]; break;
        case 13: {
            if (textStyled) {       // command 30 came before it
                SkPaint look; look.setAntiAlias(true); look.setDither(true); look.setShader(paint.refShader());
                if (textStroke >= 0) {
                    look.setStyle(SkPaint::kStroke_Style); look.setStrokeWidth(textStroke); look.setStrokeCap(cap(textCap));
                    look.setStrokeJoin(paint.getStrokeJoin()); look.setStrokeMiter(paint.getStrokeMiter()); look.setPathEffect(paint.refPathEffect());
                }
                sc::paintText(canvas, c[i + 1], g(i + 2), g(i + 3), (SkColor)c[i + 4], blend, &look);
                paint.setShader(nullptr); textStyled = false;
            } else sc::paintText(canvas, c[i + 1], g(i + 2), g(i + 3), (SkColor)c[i + 4], blend);
            i += 5; break;
        }
        case 30: textStroke = g(i + 1); textCap = c[i + 2]; textStyled = true; i += 3; break;
        case 14: {
            canvas->save();
            if (c[i + 7] != 0) canvas->clipRect(SkRect::MakeLTRB(g(i + 8), g(i + 9), g(i + 10), g(i + 11)));
            canvas->concat(SkMatrix::MakeAll(g(i + 1), g(i + 3), g(i + 5), g(i + 2), g(i + 4), g(i + 6), 0, 0, 1));
            i += 12; break;
        }
        case 15: canvas->restore(); i += 1; break;
        case 43: {      // Canvas.concat with perspective: clip, an affine, android.graphics.Matrix's nine, and back to the corner
            canvas->save();
            if (c[i + 1] != 0) canvas->clipRect(SkRect::MakeLTRB(g(i + 2), g(i + 3), g(i + 4), g(i + 5)));
            canvas->concat(SkMatrix::MakeAll(g(i + 6), g(i + 8), g(i + 10), g(i + 7), g(i + 9), g(i + 11), 0, 0, 1));
            canvas->concat(SkMatrix::MakeAll(g(i + 12), g(i + 13), g(i + 14), g(i + 15), g(i + 16), g(i + 17), g(i + 18), g(i + 19), g(i + 20)));
            canvas->translate(g(i + 21), g(i + 22));
            i += 23; break;
        }
        case 44: i += 2; break;                        // enableZ / disableZ: Android's
        case 17: {
            coloured(c[i + 1], g(i + 2));
            paint.setStrokeCap(cap(c[i + 4]));
            SkPathBuilder path(c[i + 3] != 0 ? SkPathFillType::kEvenOdd : SkPathFillType::kWinding);
            float x = g(i + 5), y = g(i + 6);
            i = readPath(c, i + 7, path);
            SkPath made = path.detach();
            if (shrink > 0) {       // InnerShadowPainter's path with its spread taken off
                SkPaint stroke; stroke.setStyle(SkPaint::kStroke_Style); stroke.setStrokeWidth(shrink * 2);
                SkPathBuilder outline;
                skpathutils::FillPathWithPaint(made, stroke, &outline);
                if (auto left = Op(made, outline.detach(), kDifference_SkPathOp)) made = *left;
            }
            canvas->translate(x, y); canvas->drawPath(made, paint); canvas->translate(-x, -y);
            paint.setShader(nullptr); break;
        }
        case 18: {
            bool difference = c[i + 1] != 0;
            SkPathBuilder path;
            i = readPath(c, i + 2, path);
            canvas->save(); canvas->clipPath(path.detach(), difference ? SkClipOp::kDifference : SkClipOp::kIntersect, true); break;
        }
        case 19: {
            if (c[i + 2] < 0) canvas->saveLayerAlphaf(nullptr, g(i + 1));
            else { SkPaint p; p.setAlphaf(g(i + 1)); p.setBlendMode((SkBlendMode)c[i + 2]); canvas->saveLayer(nullptr, &p); }
            i += 3; break;
        }
        case 31: {      // drawVertices: the corner colours, times the shader set by the gradient before where there is one
            if (i + 6 > n || c[i + 2] < 0 || c[i + 3] < 0 || 6 + 5 * (size_t)c[i + 2] + c[i + 3] > n - i) return;      // cut short
            int n = c[i + 2], m = c[i + 3], at = i + 6;
            std::vector<SkPoint> positions(n), textures(n);
            std::vector<SkColor> colors(n);
            std::vector<uint16_t> indices(m);
            for (int k = 0; k < n; k++) positions[k] = {g(at + 2 * k), g(at + 2 * k + 1)};
            at += 2 * n;
            for (int k = 0; k < n; k++) textures[k] = {g(at + 2 * k), g(at + 2 * k + 1)};
            at += 2 * n;
            for (int k = 0; k < n; k++) colors[k] = (SkColor)c[at + k];
            at += n;
            for (int k = 0; k < m; k++) indices[k] = (uint16_t)c[at + k];
            at += m;
            SkVertices::VertexMode mode = c[i + 1] == 1 ? SkVertices::kTriangleStrip_VertexMode
                : c[i + 1] == 2 ? SkVertices::kTriangleFan_VertexMode : SkVertices::kTriangles_VertexMode;
            SkPaint p;
            if (c[i + 4] != 0) p.setShader(paint.refShader());
            p.setAlphaf(g(i + 5));
            p.setBlendMode(blend);
            canvas->drawVertices(SkVertices::MakeCopy(mode, n, positions.data(), c[i + 4] != 0 ? textures.data() : nullptr,
                                                      colors.data(), m, m > 0 ? indices.data() : nullptr), SkBlendMode::kModulate, p);
            paint.setShader(nullptr);
            i = at; break;
        }
        case 32: {      // the BlurFilter of a shadow, and how far a path is shrunk before it
            float r = g(i + 1);
            paint.setMaskFilter(r > 0 ? SkMaskFilter::MakeBlur(kNormal_SkBlurStyle, 0.57735f * r + 0.5f) : nullptr);
            shrink = g(i + 2);
            i += 3; break;
        }
        case 41: wide = {g(i + 1), g(i + 2), g(i + 3), g(i + 4)}; isWide = true; i += 5; break;
        case 40: {      // the next gradient's local matrix (ShaderBrush.transform): a b c d tx ty
            shaderMatrix = SkMatrix::MakeAll(g(i + 1), g(i + 3), g(i + 5), g(i + 2), g(i + 4), g(i + 6), 0, 0, 1);
            i += 7; break;
        }
        case 20: {
            auto made = sc::gradientShader(c + i);
            if (made && !shaderMatrix.isIdentity()) made = made->makeWithLocalMatrix(shaderMatrix);
            if (made) paint.setShader(std::move(made));
            shaderMatrix = SkMatrix::I();
            i += 8 + ((c[i + 1] & 16) != 0 ? 6 : 2) * c[i + 3]; break;
        }
        case 42: {      // a RuntimeShader: the next shape's, or found by its number by a text's span
            if (i + 2 > n || c[i + 1] < 0 || 2 + (size_t)c[i + 1] > n - i) return;
            auto made = sc::runtimeShader(c + i + 2);
            if (c[i + 3] != 0) paint.setShader(std::move(made));
            i += 2 + c[i + 1]; break;
        }
        case 21: i += 8; break;                        // a ripple
        case 22: {
            coloured(c[i + 1], g(i + 2));
            paint.setStrokeCap(cap(c[i + 3]));
            canvas->drawArc(SkRect::MakeLTRB(g(i + 5), g(i + 6), g(i + 7), g(i + 8)), g(i + 9), g(i + 10), c[i + 4] != 0, paint);
            paint.setShader(nullptr); i += 11; break;
        }
        case 23: {
            if (i + 11 > n || c[i + 10] < 0 || 11 + (size_t)c[i + 10] > n - i) return;
            int32_t id = c[i + 1], inner = c[i + 10];
            auto it = player.pictures.find(id);
            if (it == player.pictures.end()) {
                int w = c[i + 2], h = c[i + 3];
                auto surface = SkSurfaces::Raster(c[i + 4] != 0 ? SkImageInfo::MakeA8(w, h) : SkImageInfo::MakeN32Premul(w, h));
                sk_sp<SkImage> made;
                if (surface) {
                    play(player, surface->getCanvas(), c + i + 11, inner);
                    made = surface->makeImageSnapshot();
                }
                it = player.pictures.emplace(id, made).first;
            }
            SkPaint p; p.setAntiAlias(true); p.setAlphaf(g(i + 7)); p.setBlendMode(blend);
            if (c[i + 8] != 0) p.setColorFilter(SkColorFilters::Blend((SkColor)c[i + 9], SkBlendMode::kSrcIn));
            if (it->second) canvas->drawImage(it->second, g(i + 5), g(i + 6), SkSamplingOptions(SkFilterMode::kLinear), &p);
            i += 11 + inner; break;
        }
        case 24: {
            SkPaint p; p.setAntiAlias(smooth); p.setDither(true); p.setAlphaf(g(i + 10)); p.setBlendMode(blend);
            if (c[i + 12] == 1) p.setColorFilter(SkColorFilters::Blend((SkColor)c[i + 14], (SkBlendMode)c[i + 15]));
            else if (c[i + 12] == 2) {
                float m[20]; for (int k = 0; k < 20; k++) m[k] = g(i + 14 + k) / (k % 5 == 4 ? 255.0f : 1.0f);
                p.setColorFilter(SkColorFilters::Matrix(m));
            }
            if (auto img = sc::image(c[i + 1]))
                canvas->drawImageRect(img, SkRect::MakeLTRB(c[i + 2], c[i + 3], c[i + 4], c[i + 5]), SkRect::MakeLTRB(g(i + 6), g(i + 7), g(i + 8), g(i + 9)),
                                      SkSamplingOptions(c[i + 11] == 0 ? SkFilterMode::kLinear : SkFilterMode::kNearest), &p, SkCanvas::kStrict_SrcRectConstraint);
            i += 14 + c[i + 13]; break;
        }
        case 47: smooth = c[i + 1] != 0; paint.setAntiAlias(smooth); i += 2; break;       // Paint.isAntiAlias
        case 25: blend = c[i + 1] < 0 ? SkBlendMode::kSrcOver : (SkBlendMode)c[i + 1]; paint.setBlendMode(blend); i += 2; break;
        case 29: {
            paint.setStrokeJoin(c[i + 1] == 0 ? SkPaint::kMiter_Join : c[i + 2] == 1 ? SkPaint::kRound_Join : c[i + 2] == 2 ? SkPaint::kBevel_Join : SkPaint::kMiter_Join);
            paint.setStrokeMiter(c[i + 1] == 0 ? 4 : g(i + 3));
            size_t at = i + 4;
            paint.setPathEffect(c[i + 1] > 2 ? sc::readPathEffect(c, at) : nullptr);
            i += 2 + c[i + 1]; break;
        }
        default: fprintf(stderr, "Compose: command %d at %zu\n", c[i], i); return;
    }
}

// The properties of a layer, as replay() sets them on Android's RenderNode.
void place(sc_player &player, int32_t id, const int32_t *p) {
    auto &l = player.layer(id);
    std::memcpy(l.props, p, sizeof(l.props));
    RenderNode &n = *l.node;
    float x = std::trunc(f(p[2])), y = std::trunc(f(p[3])), w = std::trunc(f(p[4])), h = std::trunc(f(p[5]));
    float alpha = f(p[13]), clip = f(p[14]), elevation = f(p[15]), r = f(p[16]);
    float ol = l.ol, ot = l.ot;
    n.setBounds(SkRect::MakeXYWH(x - ol, y - ot, w + ol + l.orr, h + ot + l.ob));
    n.setTranslationX(f(p[6])); n.setTranslationY(f(p[7]));
    n.setScaleX(f(p[8])); n.setScaleY(f(p[9])); n.setRotationZ(f(p[10]));
    n.setPivot({f(p[11]) + ol, f(p[12]) + ot});
    n.setShadowElevation(elevation);
    n.setAmbientShadowColor((SkColor)p[20]); n.setSpotShadowColor((SkColor)p[21]);
    if (clip > 0 || (elevation > 0 && clip != -2 && clip != -3 && clip != -4)) {       // the outline: clips, casts the shadow, or both
        bool even = r >= 0 && r == f(p[17]) && r == f(p[18]) && r == f(p[19]);
        if (even) n.setClipRRect(SkRRect::MakeRectXY(SkRect::MakeXYWH(ol, ot, w, h), r, r), SkClipOp::kIntersect, true);
        else n.setClipPath((std::isnan(r) ? player.free : corners(w, h, p + 16)).makeTransform(SkMatrix::Translate(ol, ot)), SkClipOp::kIntersect, true);
        n.setClip(clip >= 0);       // -1 with a shadow is left unclipped
    } else if (clip == -4) {        // part of the layer: a carousel item's mask
        n.setClipRect(SkRect::MakeLTRB(std::trunc(f(p[16])) + ol, std::trunc(f(p[17])) + ot, std::trunc(f(p[18])) + ol, std::trunc(f(p[19])) + ot));
        n.setClip(true);
    } else if (clip == -2 || clip == -3) {      // a scroll container: room for shadows across the scroll axis
        float o = std::round(30 * player.density), ox = clip == -2 ? o : 0, oy = o - ox;
        n.setClipRect(SkRect::MakeLTRB(ol - ox, ot - oy, ol + w + ox, ot + h + oy)); n.setClip(true);
    } else if (clip == 0 && (ol != 0 || ot != 0 || l.orr != 0 || l.ob != 0)) {     // the layer's clip, not its outsets'
        n.setClipRect(SkRect::MakeXYWH(ol, ot, w, h)); n.setClip(true);
    } else { n.setClipRect(std::nullopt); n.setClip(clip == 0); }
    n.setAlpha(alpha);
}

// Alpha, Modifier.blur and GraphicsLayerScope.renderEffect: what Android draws offscreen for.
void layerPaint(sc_player::Layer &l) {
    float alpha = f(l.props[13]);
    sk_sp<SkImageFilter> filter;
    const int32_t *c = l.effect.data();
    for (size_t i = 0; i < l.effect.size();) {
        if (c[i] == 0) {
            float rx = f(c[i + 1]), ry = f(c[i + 2]);
            auto sigma = [](float r) { return r > 0 ? 0.57735f * r + 0.5f : 0; };
            if (rx > 0 || ry > 0) filter = SkImageFilters::Blur(sigma(rx), sigma(ry), (SkTileMode)c[i + 3], filter);
            i += 4;
        } else if (c[i] == 1) { filter = SkImageFilters::Offset(f(c[i + 1]), f(c[i + 2]), filter); i += 3; }
        else if (c[i] == 3) { filter = sc::progressiveLayerBlur(c + i + 2, filter); i += 2 + c[i + 1]; }
        else if (c[i] == 4) {       // createRuntimeShaderEffect: the input's name, then a command 42
            const int32_t *name = c + i + 2, *shader = name + 1 + name[0];
            std::string input;
            for (int k = 0; k < name[0]; k++) input.push_back((char)name[1 + k]);
            auto made = sc::runtimeBuilder(shader + 2);
            if (made && made->effect()->findChild(input)) filter = SkImageFilters::RuntimeShader(*made, input, filter);
            i += 2 + c[i + 1];
        }
        else {
            float m[20]; for (int k = 0; k < 20; k++) m[k] = f(c[i + 1 + k]) / (k % 5 == 4 ? 255.0f : 1.0f);
            filter = SkImageFilters::ColorFilter(SkColorFilters::Matrix(m), filter); i += 21;
        }
    }
    if ((alpha < 1 && !l.modulate) || filter || l.offscreen || l.blend >= 0 || l.filter) {
        SkPaint p; p.setAlphaf(std::max(0.0f, std::min(alpha, 1.0f))); p.setImageFilter(filter); p.setColorFilter(l.filter);
        if (l.blend >= 0) p.setBlendMode((SkBlendMode)l.blend);
        l.node->setLayerPaint(p);
    }
    else l.node->setLayerPaint(std::nullopt);
}
// What was drawn in a layer, moved in by its outsets.
void record(sc_player &player, sc_player::Layer &l) {
    SkCanvas *canvas = l.node->beginRecording();
    canvas->translate(l.ol, l.ot);
    player.live = false;
    play(player, canvas, l.commands.data(), l.commands.size());
    l.node->setContentLive(player.live);
    l.node->endRecording();
}
}  // namespace

// The players there are, the newest last: a layer's number is one of its kind in the app, but only its own window has its drawing.
static std::vector<sc_player *> players;
static std::mutex playersLock;
sc_player *sc_player_new(void) {
    auto player = new sc_player();
    std::lock_guard<std::mutex> g(playersLock);
    players.push_back(player);
    return player;
}
void sc_player_free(sc_player *player) {
    { std::lock_guard<std::mutex> g(playersLock); std::erase(players, player); }
    delete player;
}

void sc_play(sc_player *player, const int32_t *w, int32_t count) {
    int32_t i = 0;
    // A list that was cut short must not be read past its end: `at` is where the command says how many words follow `base`.
    auto fits = [&](int32_t at, int32_t base) { return i + at < count && w[i + at] >= 0 && w[i + at] <= count - i - base; };
    while (i < count) switch (w[i]) {
        case 1: place(*player, w[i + 1], w + i); layerPaint(player->layer(w[i + 1])); i += 22; break;
        case 2: {
            if (!fits(2, 3)) return;
            auto &l = player->layer(w[i + 1]);
            l.commands.assign(w + i + 3, w + i + 3 + w[i + 2]);
            record(*player, l);
            i += 3 + w[i + 2]; break;
        }
        case 3: i += 6; break;
        case 9: {
            if (!fits(2, 3)) return;
            auto &l = player->layer(w[i + 1]); l.effect.assign(w + i + 3, w + i + 3 + w[i + 2]); layerPaint(l);
            i += 3 + w[i + 2]; break;
        }
        case 4: player->layers.erase(w[i + 1]); i += 2; break;
        case 5: sc::freeText(w[i + 1]); i += 2; break;
        case 7: player->pictures.erase(w[i + 1]); i += 2; break;
        case 12: sc::freeShader(w[i + 1]); i += 2; break;
        case 8: {
            if (!fits(1, 2)) return; SkPathBuilder p; readPath(w, i + 1, p); player->free = p.detach(); i += 2 + w[i + 1]; break; }
        case 6: if (!fits(1, 2)) return; player->roots.assign(w + i + 2, w + i + 2 + w[i + 1]); i += 2 + w[i + 1]; break;
        case 11: {
            if (!fits(12, 13)) return;
            auto &l = player->layer(w[i + 1]);
            l.node->setRotationX(f(w[i + 2])); l.node->setRotationY(f(w[i + 3])); l.node->setCameraDistance(f(w[i + 4]));
            l.offscreen = w[i + 5] == 1; l.modulate = w[i + 5] == 2; l.blend = w[i + 6];
            float ol = f(w[i + 7]), ot = f(w[i + 8]), orr = f(w[i + 9]), ob = f(w[i + 10]);
            bool moved = ol != l.ol || ot != l.ot || orr != l.orr || ob != l.ob;
            l.ol = ol; l.ot = ot; l.orr = orr; l.ob = ob;
            l.filter = nullptr;
            if (w[i + 11] == 1) l.filter = SkColorFilters::Blend((SkColor)w[i + 13], (SkBlendMode)w[i + 14]);
            else if (w[i + 11] == 2) {
                float m[20]; for (int k = 0; k < 20; k++) m[k] = f(w[i + 13 + k]) / (k % 5 == 4 ? 255.0f : 1.0f);
                l.filter = SkColorFilters::Matrix(m);
            }
            if (moved && !l.commands.empty()) record(*player, l);
            layerPaint(l);
            i += 13 + w[i + 12]; break;
        }
        default: fprintf(stderr, "Compose: op %d at %d of %d\n", w[i], i, count); return;
    }
}

// Before the first frame: the density, and Android's light above the middle of a window `width` pixels wide.
void sc_player_window(sc_player *player, float width, float density) {
    player->density = density;
    player->context->setLightingInfo({SkPoint3::Make(width / 2, 0, 600 * density), 800 * density}, {0.039f, 0.19f});
}

namespace sc {
void drawLayerAt(sc_player *player, SkCanvas *canvas, int32_t layer, float x, float y) {
    auto found = player->layers.find(layer);
    if (found == player->layers.end() || !found->second.node) return;
    const int32_t *p = found->second.props;
    canvas->save();
    canvas->translate(x - std::trunc(f(p[2])), y - std::trunc(f(p[3])));
    canvas->drawDrawable(found->second.node.get());
    canvas->restore();
}
void drawContent(sc_player *player, SkCanvas *canvas) {
    for (int32_t id : player->roots) canvas->drawDrawable(player->node(id).get());
    if (auto &p = player->dragged) canvas->drawImage(p, std::round(player->dragX - p->width() / 2.f), std::round(player->dragY - p->height() / 2.f));
}
void drawRoots(sc_player *player, SkCanvas *canvas, SkColor background) {
    canvas->clear(background);
    drawContent(player, canvas);
}
}

int32_t sc_layer_image(int32_t layer, int32_t width, int32_t height) {
    SkBitmap out;
    if (width <= 0 || height <= 0 || !out.tryAllocN32Pixels(width, height)) return 0;
    std::lock_guard<std::mutex> g(playersLock);
    for (auto p = players.rbegin(); p != players.rend(); ++p) {
        if ((*p)->layers.find(layer) == (*p)->layers.end()) continue;
        out.eraseColor(SK_ColorTRANSPARENT);
        SkCanvas canvas(out);
        sc::drawLayerAt(*p, &canvas, layer, 0, 0);
        return sc::keepImage(out);
    }
    return 0;
}

void sc_player_drag(sc_player *player, int32_t image) { player->dragged = image ? sc::image(image) : nullptr; }
void sc_player_drag_at(sc_player *player, float x, float y) { player->dragX = x; player->dragY = y; }

bool sc_render_rgba(sc_player *player, int32_t width, int32_t height, uint8_t *out) {
    auto info = SkImageInfo::Make(width, height, kRGBA_8888_SkColorType, kPremul_SkAlphaType);
    auto surface = SkSurfaces::WrapPixels(info, out, static_cast<size_t>(width) * 4);
    if (!surface) return false;
    sc::drawRoots(player, surface->getCanvas(), SK_ColorWHITE);
    return true;
}

static sk_sp<SkSurface> drawn(sc_player *player, int32_t width, int32_t height) {
    auto surface = SkSurfaces::Raster(SkImageInfo::MakeN32Premul(width, height));
    if (!surface) return nullptr;
    SkCanvas *canvas = surface->getCanvas();
    canvas->clear(SK_ColorWHITE);
    sc::drawContent(player, canvas);
    return surface;
}

uint32_t sc_render_pixel(sc_player *player, int32_t width, int32_t height, int32_t x, int32_t y) {
    auto surface = drawn(player, width, height);
    SkPixmap pixels;
    return surface && surface->peekPixels(&pixels) && x >= 0 && y >= 0 && x < width && y < height ? pixels.getColor(x, y) : 0;
}

bool sc_render_png(sc_player *player, int32_t width, int32_t height, const char *path) {
    auto surface = drawn(player, width, height);
    if (!surface) return false;
    SkPixmap pixels;
    if (!surface->peekPixels(&pixels)) return false;
    SkFILEWStream out(path);
    return out.isValid() && SkPngEncoder::Encode(&out, pixels, {});
}

namespace sc {
void playInto(SkCanvas *canvas, const int32_t *words, int32_t count) { sc_player once; play(once, canvas, words, count); }
}
