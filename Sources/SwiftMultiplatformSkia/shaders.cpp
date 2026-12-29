// SPDX-License-Identifier: Apache-2.0
// A brush's words (Recorder.android.swift) as a Skia shader: a gradient or picture, its matrix, two brushes in one, and a shader of
// the app's own. AGSL is Skia's own language, so Android's source runs as it is. What RuntimeShaders.android.kt does on Android.
#include "skia_common.h"
#include <algorithm>

#include "include/core/SkShader.h"
#include "include/core/SkTileMode.h"
#include "include/effects/SkGradientShader.h"
#include "include/effects/SkRuntimeEffect.h"

namespace {
struct Made { sk_sp<SkRuntimeEffect> effect; sk_sp<SkShader> last; };
std::map<int32_t, Made> made;
std::mutex guard;

std::string words(const int32_t *c, size_t &i) {      // how many UTF-16 units, then they; a shader's source is plain ASCII but for comments
    std::string out;
    for (int32_t k = 0; k < c[i]; k++) out.push_back(c[i + 1 + k] < 128 ? (char)c[i + 1 + k] : '?');
    i += 1 + c[i];
    return out;
}
SkMatrix affine(const int32_t *c) { return SkMatrix::MakeAll(sc::f(c[0]), sc::f(c[2]), sc::f(c[4]), sc::f(c[1]), sc::f(c[3]), sc::f(c[5]), 0, 0, 1); }
}

namespace sc {
sk_sp<SkShader> gradientShader(const int32_t *c) {
    auto g = [&](size_t k) { return f(c[k]); };
    // Bit 16: a colour outside sRGB, so each stop also has its colour as four floats (Recorder.putGradient).
    int kind = c[1] & 15, count = c[3];
    bool parts = (c[1] & 16) != 0;
    if (kind == 3) {
        auto img = image(c[4]);
        if (!img) return nullptr;
        SkMatrix m = SkMatrix::MakeAll(g(7), 0, g(5), 0, g(7), g(6), 0, 0, 1);
        return img->makeShader((SkTileMode)(c[2] & 255), (SkTileMode)(c[2] >> 8), SkSamplingOptions(SkFilterMode::kLinear), &m);
    }
    std::vector<SkColor4f> colors(count);
    std::vector<SkScalar> stops(count);
    for (int k = 0; k < count; k++) {
        size_t at = 8 + 2 * count + 4 * k;
        colors[k] = parts ? SkColor4f{g(at), g(at + 1), g(at + 2), g(at + 3)} : SkColor4f::FromColor((SkColor)c[8 + k]);
        stops[k] = g(8 + count + k);
    }
    auto srgb = SkColorSpace::MakeSRGB();
    SkPoint pts[2] = {{g(4), g(5)}, {g(6), g(7)}};
    auto tile = (SkTileMode)(c[2] & 255);
    // As hwui: stops blend premultiplied, so a fade to clear keeps its colour.
    auto premul = SkGradientShader::kInterpolateColorsInPremul_Flag;
    if (kind == 0) return SkGradientShader::MakeLinear(pts, colors.data(), srgb, stops.data(), count, tile, premul);
    if (kind == 1) return SkGradientShader::MakeRadial(pts[0], std::max(g(6), 0.01f), colors.data(), srgb, stops.data(), count, tile, premul);
    return SkGradientShader::MakeSweep(pts[0].x(), pts[0].y(), colors.data(), srgb, stops.data(), count, premul);
}

// `c`: number, apply, the local matrix, the source, the uniforms. Null when the source does not compile.
std::unique_ptr<SkRuntimeShaderBuilder> runtimeBuilder(const int32_t *c) {
    size_t i = 8;
    std::string source = words(c, i);
    sk_sp<SkRuntimeEffect> effect;
    {
        std::lock_guard<std::mutex> g(guard);
        auto found = made.find(c[0]);
        if (found == made.end()) {
            auto result = SkRuntimeEffect::MakeForShader(SkString(source.c_str()));
            if (!result.effect) fprintf(stderr, "Compose: RuntimeShader does not compile: %s\n", result.errorText.c_str());
            found = made.emplace(c[0], Made{result.effect, nullptr}).first;
        }
        effect = found->second.effect;
    }
    if (!effect) return nullptr;
    auto out = std::make_unique<SkRuntimeShaderBuilder>(effect);
    int32_t count = c[i++];
    for (int32_t k = 0; k < count; k++) {
        int32_t kind = c[i++];
        std::string name = words(c, i);
        int32_t n = kind == 2 ? 1 : c[i++];
        size_t from = i;
        i += n;
        if (kind == 3) {
            if (!effect->findChild(name)) fprintf(stderr, "Compose: RuntimeShader has no input '%s'\n", name.c_str());
            else if (n > 0) out->child(name) = brushShader(c + from, SkMatrix::I());
            continue;
        }
        auto uniform = effect->findUniform(name);
        using Type = SkRuntimeEffect::Uniform::Type;
        bool whole = uniform && uniform->type >= Type::kInt;
        size_t size = kind == 2 ? 16 : 4 * (size_t)n;
        if (!uniform || uniform->sizeInBytes() != size || whole != (kind == 1)) {
            fprintf(stderr, "Compose: RuntimeShader has no such uniform '%s' of that type and size\n", name.c_str());
            continue;
        }
        if (kind == 0) { std::vector<float> v(n); std::memcpy(v.data(), c + from, size); out->uniform(name).set(v.data(), n); }
        else if (kind == 1) { std::vector<int> v(c + from, c + from + n); out->uniform(name).set(v.data(), n); }
        else { SkColor4f color = SkColor4f::FromColor((SkColor)c[from]); out->uniform(name).set(color.vec(), 4); }
    }
    return out;
}

sk_sp<SkShader> runtimeShader(const int32_t *c) {
    auto builder = runtimeBuilder(c);
    // A shape keeps no colour of its own where its shader can't be made.
    SkMatrix local = affine(c + 2);
    auto shader = builder ? builder->makeShader(&local) : SkShaders::Color(SK_ColorTRANSPARENT);
    std::lock_guard<std::mutex> g(guard);
    made[c[0]].last = shader;
    return shader;
}
sk_sp<SkShader> madeShader(int32_t id) {
    std::lock_guard<std::mutex> g(guard);
    auto found = made.find(id);
    return found == made.end() ? nullptr : found->second.last;
}
void freeShader(int32_t id) { std::lock_guard<std::mutex> g(guard); made.erase(id); }

sk_sp<SkShader> brushShader(const int32_t *c, const SkMatrix &more) {
    sk_sp<SkShader> s;
    switch (c[0]) {
        case 40: s = brushShader(c + 7, affine(c + 1)); break;
        case 42: s = runtimeShader(c + 2); break;
        case 46: {
            auto dst = brushShader(c + 3, SkMatrix::I()), src = brushShader(c + 3 + c[2], SkMatrix::I());
            if (dst && src) s = SkShaders::Blend((SkBlendMode)c[1], std::move(dst), std::move(src));
            break;
        }
        default: s = gradientShader(c);
    }
    return s && !more.isIdentity() ? s->makeWithLocalMatrix(more) : s;
}
}
