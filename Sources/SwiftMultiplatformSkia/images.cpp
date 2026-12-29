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
// Modified for SwiftMultiplatform: AndroidImageBitmap.android.kt's bitmaps with Skia, and android.graphics.Path.op.
#include "skia_common.h"
#include <algorithm>

#include "include/codec/SkCodec.h"
#include "include/codec/SkEncodedOrigin.h"
#include "include/codec/SkGifDecoder.h"
#include "include/codec/SkJpegDecoder.h"
#include "include/codec/SkPngDecoder.h"
#include "include/codec/SkWebpDecoder.h"
#include "include/pathops/SkPathOps.h"

namespace {
std::map<int32_t, SkBitmap> bitmaps;
std::mutex lock;          // bitmaps are made, read and let go of on any thread
int32_t next = 1;

int32_t keep(const SkBitmap &b) { std::lock_guard<std::mutex> g(lock); bitmaps[next] = b; return next++; }
bool get(int32_t id, SkBitmap &b) {
    std::lock_guard<std::mutex> g(lock);
    auto it = bitmaps.find(id);
    if (it == bitmaps.end()) return false;
    b = it->second; return true;
}
// The SkImage of each bitmap that was drawn, made again only after the bitmap changed: RasterFromBitmap copies the pixels.
std::map<int32_t, std::pair<uint32_t, sk_sp<SkImage>>> made;      // under `lock`
// android.graphics.ColorSpace.Named's numbers; what Skia has no equal of stays sRGB.
sk_sp<SkColorSpace> spaceOf(int named) {
    switch (named) {
        case 1: case 3: return SkColorSpace::MakeSRGBLinear();
        case 5: return SkColorSpace::MakeRGB(SkNamedTransferFn::kRec2020, SkNamedGamut::kRec2020);
        case 7: return SkColorSpace::MakeRGB(SkNamedTransferFn::kSRGB, SkNamedGamut::kDisplayP3);
        case 10: return SkColorSpace::MakeRGB(SkNamedTransferFn::k2Dot2, SkNamedGamut::kAdobeRGB);
        default: return SkColorSpace::MakeSRGB();
    }
}
SkImageInfo argb(int w, int h) { return SkImageInfo::Make(w, h, kBGRA_8888_SkColorType, kUnpremul_SkAlphaType, SkColorSpace::MakeSRGB()); }
}

namespace sc {
int32_t keepImage(const SkBitmap &b) { return keep(b); }
sk_sp<SkImage> image(int32_t id) {
    std::lock_guard<std::mutex> g(lock);
    auto it = bitmaps.find(id);
    if (it == bitmaps.end()) return nullptr;
    auto &kept = made[id];
    if (!kept.second || kept.first != it->second.getGenerationID()) kept = {it->second.getGenerationID(), SkImages::RasterFromBitmap(it->second)};
    return kept.second;
}
}

int32_t sc_image_create(int32_t width, int32_t height, int32_t config, bool alpha, const int32_t *pixels) {
    int32_t space = config >> 4;          // the colour space rides above the config's number
    config &= 15;
    if (config == 4) return 0;          // Android can't make an empty HARDWARE bitmap; Compose fails there too.
    SkColorType type = config == 1 ? kAlpha_8_SkColorType : config == 2 ? kRGB_565_SkColorType : config == 3 ? kRGBA_F16_SkColorType : kN32_SkColorType;
    SkBitmap b;
    if (!b.tryAllocPixels(SkImageInfo::Make(width, height, type, alpha && config != 2 ? kPremul_SkAlphaType : kOpaque_SkAlphaType, spaceOf(space)))) return 0;
    b.eraseColor(alpha ? SK_ColorTRANSPARENT : SK_ColorBLACK);
    if (pixels) b.writePixels(SkPixmap(argb(width, height), pixels, width * 4));
    return keep(b);
}

int32_t sc_image_from_bytes(const void *rgba, int32_t width, int32_t height, bool f16, bool alpha, bool p3) {
    auto space = p3 ? SkColorSpace::MakeRGB(SkNamedTransferFn::kSRGB, SkNamedGamut::kDisplayP3) : SkColorSpace::MakeSRGB();
    auto info = SkImageInfo::Make(width, height, f16 ? kRGBA_F16_SkColorType : kRGBA_8888_SkColorType, alpha ? kPremul_SkAlphaType : kOpaque_SkAlphaType, space);
    SkBitmap b;
    if (!b.tryAllocPixels(info)) return 0;
    b.writePixels(SkPixmap(info, rgba, info.minRowBytes()));
    return keep(b);
}

void sc_image_free(int32_t id) { std::lock_guard<std::mutex> g(lock); bitmaps.erase(id); made.erase(id); }

void sc_image_read(int32_t id, int32_t x, int32_t y, int32_t width, int32_t height, int32_t *out) {
    SkBitmap b;
    if (get(id, b)) b.readPixels(argb(width, height), out, width * 4, x, y);
}

int32_t sc_image_decode(const uint8_t *bytes, int32_t count, const char *path, int32_t width, int32_t height, int32_t fit, int32_t *out) {
    sk_sp<SkData> data = bytes ? SkData::MakeWithCopy(bytes, count) : SkData::MakeFromFileName(path);
    if (!data) return 0;
    const SkCodecs::Decoder decoders[] = {SkPngDecoder::Decoder(), SkJpegDecoder::Decoder(), SkWebpDecoder::Decoder(), SkGifDecoder::Decoder()};
    auto codec = SkCodec::MakeFromData(data, decoders);
    if (!codec) return 0;
    SkBitmap full;
    SkImageInfo info = codec->getInfo().makeColorType(kN32_SkColorType).makeColorSpace(SkColorSpace::MakeSRGB());
    if (info.alphaType() == kUnpremul_SkAlphaType) info = info.makeAlphaType(kPremul_SkAlphaType);
    if (!full.tryAllocPixels(info) || codec->getPixels(info, full.getPixels(), full.rowBytes()) != SkCodec::kSuccess) return 0;
    // The way up its EXIF data says, as ImageDecoder gives it, before any size is taken.
    SkEncodedOrigin origin = codec->getOrigin();
    if (origin != kTopLeft_SkEncodedOrigin) {
        if (SkEncodedOriginSwapsWidthHeight(origin)) info = info.makeWH(info.height(), info.width());
        SkBitmap turned;
        if (!turned.tryAllocPixels(info)) return 0;
        turned.eraseColor(SK_ColorTRANSPARENT);
        SkCanvas canvas(turned);
        canvas.concat(SkEncodedOriginToMatrix(origin, info.width(), info.height()));
        canvas.drawImage(full.asImage(), 0, 0);
        full = turned;
    }
    // `fit` 0: `width` is the most the long side may have. 1: inside the box, 2: covering it, 3: exactly the box.
    int w = info.width(), h = info.height(), tw = w, th = h;
    double x = width > 0 ? (double)width / w : 0, y = height > 0 ? (double)height / h : 0;
    double scale = fit == 0 ? (width > 0 ? (double)width / std::max(w, h) : 1) : !x || !y ? (x ? x : y ? y : 1) : fit == 2 ? std::max(x, y) : std::min(x, y);
    if (fit == 3 && x && y) { tw = width; th = height; }
    else if (scale < 1) { tw = std::max(1, (int)std::lround(w * scale)); th = std::max(1, (int)std::lround(h * scale)); }
    SkBitmap result = full;
    if (tw != w || th != h) {
        SkBitmap small;
        if (!small.tryAllocPixels(info.makeWH(tw, th))) return 0;
        full.pixmap().scalePixels(small.pixmap(), SkSamplingOptions(SkFilterMode::kLinear, SkMipmapMode::kLinear));
        result = small;
    }
    out[0] = tw; out[1] = th; out[2] = info.isOpaque() ? 0 : 8;
    return keep(result);
}

void sc_image_draw(int32_t id, const int32_t *words, int32_t count) {
    SkBitmap b;
    if (!get(id, b)) return;
    SkCanvas canvas(b);
    sc::playInto(&canvas, words, count);
    b.notifyPixelsChanged();
}

static SkPath pathOf(const float *w, int32_t n) {
    SkPathBuilder p(w[0] == 1 ? SkPathFillType::kEvenOdd : SkPathFillType::kWinding);
    int i = 1;
    while (i < n) switch ((int)w[i++]) {
        case 0: p.moveTo(w[i], w[i + 1]); i += 2; break;
        case 1: p.lineTo(w[i], w[i + 1]); i += 2; break;
        case 2: p.quadTo(w[i], w[i + 1], w[i + 2], w[i + 3]); i += 4; break;
        case 3: p.cubicTo(w[i], w[i + 1], w[i + 2], w[i + 3], w[i + 4], w[i + 5]); i += 6; break;
        default: p.close();
    }
    return p.detach();
}

// The result's curves become lines, as Path.approximate gives them: (verb, x, y), 0 to move and 1 for a line.
int32_t sc_path_op(const float *a, int32_t na, const float *b, int32_t nb, int32_t op, float tolerance, float *out, int32_t capacity) {
    static const SkPathOp ops[] = {kDifference_SkPathOp, kIntersect_SkPathOp, kUnion_SkPathOp, kXOR_SkPathOp, kReverseDifference_SkPathOp};
    auto r = Op(pathOf(a, na), pathOf(b, nb), ops[op]);
    if (!r) return -1;
    std::vector<float> v{r->getFillType() == SkPathFillType::kEvenOdd ? 1.0f : 0.0f};
    // Lines keep their end points, so corners stay; only curves are cut into pieces.
    auto put = [&](int verb, SkPoint p) { v.push_back((float)verb); v.push_back(p.x()); v.push_back(p.y()); };
    auto curve = [&](const SkPoint *q, bool cubic) {
        float chord = SkPoint::Distance(q[0], q[1]) + SkPoint::Distance(q[1], q[2]) + (cubic ? SkPoint::Distance(q[2], q[3]) : 0);
        int n = std::min(256, std::max(2, (int)std::ceil(std::sqrt(chord / std::max(tolerance, 0.01f)) * 2)));
        for (int k = 1; k <= n; k++) {
            float t = (float)k / n, u = 1 - t;
            put(1, cubic ? SkPoint::Make(u*u*u*q[0].x() + 3*u*u*t*q[1].x() + 3*u*t*t*q[2].x() + t*t*t*q[3].x(),
                                         u*u*u*q[0].y() + 3*u*u*t*q[1].y() + 3*u*t*t*q[2].y() + t*t*t*q[3].y())
                         : SkPoint::Make(u*u*q[0].x() + 2*u*t*q[1].x() + t*t*q[2].x(), u*u*q[0].y() + 2*u*t*q[1].y() + t*t*q[2].y()));
        }
    };
    SkPath::Iter it(*r, false);
    SkPoint q[4];
    for (SkPath::Verb verb; (verb = it.next(q)) != SkPath::kDone_Verb;) {
        if (verb == SkPath::kMove_Verb) put(0, q[0]);
        else if (verb == SkPath::kLine_Verb) put(1, q[1]);
        else if (verb == SkPath::kQuad_Verb) curve(q, false);
        else if (verb == SkPath::kCubic_Verb) curve(q, true);
        else if (verb == SkPath::kConic_Verb) {
            SkPoint quads[9];      // four quadratics
            int count = SkPath::ConvertConicToQuads(q[0], q[1], q[2], it.conicWeight(), quads, 2);
            for (int k = 0; k < count; k++) curve(quads + k * 2, false);
        }
    }
    if ((int32_t)v.size() <= capacity) std::copy(v.begin(), v.end(), out);
    return (int32_t)v.size();
}
