// Copyright 2023, Christopher Banes and the Haze project contributors
// SPDX-License-Identifier: Apache-2.0

// Modified for SwiftMultiplatform: HazeBlur.android.kt and HazeGlass.android.kt (Platforms/Android) on Skia's image filters, with
// the noise of Haze's skiko sources. The settings and the glass shaders' text come from Swift (HazeBlur.android.swift).
#include "skia_common.h"

#include "include/core/SkColorFilter.h"
#include "include/core/SkDrawable.h"
#include "include/core/SkShader.h"
#include "include/core/SkSurface.h"
#include "include/effects/SkGradientShader.h"
#include "include/effects/SkImageFilters.h"
#include "include/effects/SkPerlinNoiseShader.h"
#include "include/effects/SkRuntimeEffect.h"

namespace {
const char *kCombinedNoiseTint = R"SKSL(
  uniform shader content;
  uniform shader noise;
  uniform float noiseAlpha;
  layout(color) uniform half4 tintColor;

  half guardedDivide(half numerator, half denominator) {
    return denominator == 0.0 ? 0.0 : numerator / denominator;
  }

  half softLightComponent(half2 source, half2 destination) {
    if (2.0 * source.x <= source.y) {
      return guardedDivide(
        destination.x * destination.x * (source.y - 2.0 * source.x),
        destination.y
      ) + (1.0 - destination.y) * source.x
        + destination.x * (-source.y + 2.0 * source.x + 1.0);
    } else if (4.0 * destination.x <= destination.y) {
      half destinationSquared = destination.x * destination.x;
      half destinationCubed = destinationSquared * destination.x;
      half destinationAlphaSquared = destination.y * destination.y;
      half destinationAlphaCubed = destinationAlphaSquared * destination.y;
      return guardedDivide(
        destinationAlphaSquared
          * (source.x - destination.x * (3.0 * source.y - 6.0 * source.x - 1.0))
          + 12.0 * destination.y * destinationSquared * (source.y - 2.0 * source.x)
          - 16.0 * destinationCubed * (source.y - 2.0 * source.x)
          - destinationAlphaCubed * source.x,
        destinationAlphaSquared
      );
    } else {
      return destination.x * (source.y - 2.0 * source.x + 1.0)
        + source.x
        - sqrt(destination.y * destination.x) * (source.y - 2.0 * source.x)
        - destination.y * source.x;
    }
  }

  half4 softLight(half4 source, half4 destination) {
    if (destination.a == 0.0) {
      return source;
    }
    return half4(
      softLightComponent(source.ra, destination.ra),
      softLightComponent(source.ga, destination.ga),
      softLightComponent(source.ba, destination.ba),
      source.a + (1.0 - source.a) * destination.a
    );
  }

  half4 main(float2 coord) {
    half4 blurred = content.eval(coord);
    half4 noiseColor = noise.eval(coord) * noiseAlpha;
    half4 withNoise = softLight(noiseColor, blurred);
    half4 tint = tintColor.rgb1 * tintColor.a;
    return tint + withNoise * (1.0 - tintColor.a);
  }
)SKSL";
const char *kProgressiveDown = R"SKSL(
    uniform shader content;
    uniform float blurRadius;
    uniform vec4 crop;
    uniform float2 maskOrigin;
    uniform float edgeRepeat;
    uniform shader mask;

    const half maxRadius = 150.0;

    vec2 clampToCrop(vec2 coord) {
      vec2 midpoint = (crop.xy + crop.zw) / 2.0;
      vec2 lower = min(crop.xy + vec2(0.5), midpoint);
      vec2 upper = max(crop.zw - vec2(0.5), midpoint);
      return clamp(coord, lower, upper);
    }

    vec4 sampleContent(vec2 coord, bool repeatsEdge) {
      return content.eval(repeatsEdge ? clampToCrop(coord) : coord);
    }

    vec4 blur(vec2 coord, float radius) {
      // Truncate the radius
      half r = floor(radius + 0.5);

      // Need to use float and vec here for higher precision, otherwise we see
      // visually clipping on certain devices (Samsung for example)
      // https://github.com/chrisbanes/haze/issues/520
      float sigma = max(radius / 2.0, 1.0);
      float weightSum = 1.0;
      // Unclipped expanded layers need unclamped samples to fade beyond the repeated edge.
      bool repeatsEdge = all(greaterThanEqual(coord, crop.xy - vec2(edgeRepeat))) &&
        all(lessThanEqual(coord, crop.zw + vec2(edgeRepeat)));
      vec4 result = sampleContent(coord, repeatsEdge);

      // Incremental Gaussian recurrence (GPU Gems 3, ch. 40):
      // g(x) = exp(-x^2 / (2 * sigma^2)), g(x + 1) = g(x) * a^(2x + 1) with a = exp(-0.5 / sigma^2).
      float a = exp(-0.5 / (sigma * sigma));
      float a2 = a * a;
      float g = a;
      float q = a2 * a;

      // Windows Direct3D stalls on first draw with an early break (issue #1260).
      for (half i = 1.0; i < maxRadius; i += 2.0) {
        if (i < r) {
          float weightL = g;
          g *= q;
          q *= a2;
          float weightH = g;
          g *= q;
          q *= a2;
          float weight = weightL + weightH;
          vec2 offset = vec2(0.0, i + weightH / weight);

          vec2 newCoord = coord - offset;
          if (newCoord.x >= crop[0] && newCoord.y >= crop[1]) {
            result += weight * sampleContent(newCoord, repeatsEdge);
            weightSum += weight;
          }

          newCoord = coord + offset;
          if (newCoord.x <= crop[2] && newCoord.y <= crop[3]) {
            result += weight * sampleContent(newCoord, repeatsEdge);
            weightSum += weight;
          }
        } else { break; }
      }

      // Check if radius is odd
      if (r < maxRadius && mod(r, 2.0) == 1.0) {
        float weight = g;
        vec2 offset = vec2(0.0, r);

        vec2 newCoord = coord - offset;
        if (newCoord.x >= crop[0] && newCoord.y >= crop[1]) {
          result += weight * sampleContent(newCoord, repeatsEdge);
          weightSum += weight;
        }

        newCoord = coord + offset;
        if (newCoord.x <= crop[2] && newCoord.y <= crop[3]) {
          result += weight * sampleContent(newCoord, repeatsEdge);
          weightSum += weight;
        }
      }

      return result / weightSum;
    }

    vec4 main(vec2 coord) {
      // Offset the coord for the mask, but coerce it to be at least 0, 0
      vec2 maskCoord = max(coord - maskOrigin, vec2(0.0, 0.0));
      float intensity = mask.eval(maskCoord).a;

      return blur(coord, mix(0.0, blurRadius, intensity));
    }
  )SKSL";
const char *kProgressiveAcross = R"SKSL(
    uniform shader content;
    uniform float blurRadius;
    uniform vec4 crop;
    uniform float2 maskOrigin;
    uniform float edgeRepeat;
    uniform shader mask;

    const half maxRadius = 150.0;

    vec2 clampToCrop(vec2 coord) {
      vec2 midpoint = (crop.xy + crop.zw) / 2.0;
      vec2 lower = min(crop.xy + vec2(0.5), midpoint);
      vec2 upper = max(crop.zw - vec2(0.5), midpoint);
      return clamp(coord, lower, upper);
    }

    vec4 sampleContent(vec2 coord, bool repeatsEdge) {
      return content.eval(repeatsEdge ? clampToCrop(coord) : coord);
    }

    vec4 blur(vec2 coord, float radius) {
      // Truncate the radius
      half r = floor(radius + 0.5);

      // Need to use float and vec here for higher precision, otherwise we see
      // visually clipping on certain devices (Samsung for example)
      // https://github.com/chrisbanes/haze/issues/520
      float sigma = max(radius / 2.0, 1.0);
      float weightSum = 1.0;
      // Unclipped expanded layers need unclamped samples to fade beyond the repeated edge.
      bool repeatsEdge = all(greaterThanEqual(coord, crop.xy - vec2(edgeRepeat))) &&
        all(lessThanEqual(coord, crop.zw + vec2(edgeRepeat)));
      vec4 result = sampleContent(coord, repeatsEdge);

      // Incremental Gaussian recurrence (GPU Gems 3, ch. 40):
      // g(x) = exp(-x^2 / (2 * sigma^2)), g(x + 1) = g(x) * a^(2x + 1) with a = exp(-0.5 / sigma^2).
      float a = exp(-0.5 / (sigma * sigma));
      float a2 = a * a;
      float g = a;
      float q = a2 * a;

      // Windows Direct3D stalls on first draw with an early break (issue #1260).
      for (half i = 1.0; i < maxRadius; i += 2.0) {
        if (i < r) {
          float weightL = g;
          g *= q;
          q *= a2;
          float weightH = g;
          g *= q;
          q *= a2;
          float weight = weightL + weightH;
          vec2 offset = vec2(i + weightH / weight, 0.0);

          vec2 newCoord = coord - offset;
          if (newCoord.x >= crop[0] && newCoord.y >= crop[1]) {
            result += weight * sampleContent(newCoord, repeatsEdge);
            weightSum += weight;
          }

          newCoord = coord + offset;
          if (newCoord.x <= crop[2] && newCoord.y <= crop[3]) {
            result += weight * sampleContent(newCoord, repeatsEdge);
            weightSum += weight;
          }
        } else { break; }
      }

      // Check if radius is odd
      if (r < maxRadius && mod(r, 2.0) == 1.0) {
        float weight = g;
        vec2 offset = vec2(r, 0.0);

        vec2 newCoord = coord - offset;
        if (newCoord.x >= crop[0] && newCoord.y >= crop[1]) {
          result += weight * sampleContent(newCoord, repeatsEdge);
          weightSum += weight;
        }

        newCoord = coord + offset;
        if (newCoord.x <= crop[2] && newCoord.y <= crop[3]) {
          result += weight * sampleContent(newCoord, repeatsEdge);
          weightSum += weight;
        }
      }

      return result / weightSum;
    }

    vec4 main(vec2 coord) {
      // Offset the coord for the mask, but coerce it to be at least 0, 0
      vec2 maskCoord = max(coord - maskOrigin, vec2(0.0, 0.0));
      float intensity = mask.eval(maskCoord).a;

      return blur(coord, mix(0.0, blurRadius, intensity));
    }
  )SKSL";
// In the order of GLASS_UNIFORMS and RIM_UNIFORMS in HazeGlass.android.kt.
const char *kGlassUniforms[] = {"sampleStep", "refractionStrength", "refractionFoldStrength", "ambientResponse", "edgeSoftness", "refractionHeight",
    "edgeRefractionWidth", "chromaticAberrationStrength", "surfaceProfile", "chromaticAberrationMode", "contrast", "whitePoint", "chromaMultiplier",
    "refractionScale", "contentNormalBlend", "fresnelExponent"};
const char *kRimUniforms[] = {"sampleStep", "specularIntensity", "specularExponent", "edgeSoftness", "rimHighlightIntensity", "rimHighlightWidth",
    "rimHighlightSides", "edgeOutlineWidth", "edgeOutlineTopAndBottomStrength", "outlinePixelWidth", "coversNodeBoundEdges"};
std::string glassSource[2];

sk_sp<SkRuntimeEffect> compile(const char *source) {
    auto made = SkRuntimeEffect::MakeForShader(SkString(source));
    if (!made.effect) fprintf(stderr, "Compose: a shader does not compile: %s\n", made.errorText.c_str());
    return made.effect;
}
sk_sp<SkRuntimeEffect> glass() { static auto e = compile(glassSource[0].c_str()); return e; }
sk_sp<SkRuntimeEffect> rim() { static auto e = compile(glassSource[1].c_str()); return e; }

SkV4 colour(int32_t argb) {
    SkColor c = (SkColor)argb;
    return {SkColorGetR(c) / 255.0f, SkColorGetG(c) / 255.0f, SkColorGetB(c) / 255.0f, SkColorGetA(c) / 255.0f};
}
sk_sp<SkShader> noiseShader() {
    static auto shader = SkShaders::MakeFractalNoise(0.45f, 0.45f, 4, 2.0f);
    return shader;
}
// A gradient as Swift writes it, from its command word.
sk_sp<SkShader> gradient(const int32_t *c, const SkMatrix &m) {
    auto g = [&](int k) { return sc::f(c[k]); };
    int kind = c[1], count = c[3];
    auto tile = (SkTileMode)c[2];
    std::vector<SkColor> colors(count);
    std::vector<float> stops(count);
    for (int k = 0; k < count; k++) { colors[k] = (SkColor)c[8 + k]; stops[k] = g(8 + count + k); }
    SkPoint pts[2] = {{g(4), g(5)}, {g(6), g(7)}};
    if (kind == 0) return SkGradientShader::MakeLinear(pts, colors.data(), stops.data(), count, tile, 0, &m);
    if (kind == 1) return SkGradientShader::MakeRadial(pts[0], std::max(g(6), 0.01f), colors.data(), stops.data(), count, tile, 0, &m);
    return SkGradientShader::MakeSweep(pts[0].x(), pts[0].y(), colors.data(), stops.data(), count, 0, &m);
}

// The places of the values: see HazeBlur.android.swift.
struct Words {
    std::vector<int32_t> c;
    float f(int i) const { return sc::f(c[i]); }
    bool bounded() const { return c[1] & 1; }
    bool isGlass() const { return c[1] & 4; }
    float l() const { return f(6); }
    float t() const { return f(7); }
    float r() const { return f(8); }
    float b() const { return f(9); }
    int sources() const { return c[13]; }
    float width() const { return std::max(std::round((r() - l()) * f(11)), 1.0f); }
    float height() const { return std::max(std::round((b() - t()) * f(11)), 1.0f); }
};

// createRenderEffect: what is done to the capture. Null leaves it as it is.
sk_sp<SkImageFilter> blurFilter(const Words &z) {
    float width = z.width(), height = z.height(), sx = width / (z.r() - z.l()), sy = height / (z.b() - z.t());
    SkRect all = SkRect::MakeWH(width, height);
    const int32_t *c = z.c.data();
    int i = 14 + 3 * z.sources();
    float radius = z.f(i), noise = z.f(i + 1);
    auto tile = (SkTileMode)c[i + 2];
    int count = c[i + 3];
    i += 4;
    SkMatrix local = SkMatrix::Scale(sx, sy);
    local.postTranslate(-z.l() * sx, -z.t() * sy);
    auto brush = [&](const SkMatrix &m) -> sk_sp<SkShader> {
        int n = c[i], at = i + 1;
        i = at + n;
        return n == 0 ? nullptr : gradient(c + at, m);
    };
    struct Tint { int kind; SkBlendMode mode; SkColor color; sk_sp<SkShader> brush; sk_sp<SkColorFilter> filter; };
    std::vector<Tint> tints;
    for (int k = 0; k < count; k++) {
        Tint t{c[i], (SkBlendMode)c[i + 1], 0, nullptr, nullptr};
        i += 2;
        if (t.kind == 0) t.color = (SkColor)c[i++];
        else if (t.kind == 1) t.brush = brush(local);
        else {
            float m[20];
            for (int j = 0; j < 20; j++) m[j] = z.f(i + j) / (j % 5 == 4 ? 255.0f : 1.0f);
            t.filter = SkColorFilters::Matrix(m);
            i += 20;
        }
        tints.push_back(std::move(t));
    }
    auto mask = brush(local);
    int progressiveAt = i;
    auto progressive = brush(local);

    auto filled = [&](sk_sp<SkShader> s) { return SkImageFilters::Shader(std::move(s), all); };
    auto blend = [&](sk_sp<SkImageFilter> under, sk_sp<SkImageFilter> over, SkBlendMode mode) {
        return SkImageFilters::Blend(mode, std::move(under), std::move(over), all);
    };
    auto masked = [&](sk_sp<SkImageFilter> e, const sk_sp<SkShader> &m) { return m ? blend(filled(m), std::move(e), SkBlendMode::kSrcIn) : e; };

    sk_sp<SkImageFilter> blur;
    if (progressive) {
        // Its own position: the shader moves the coordinates itself.
        i = progressiveAt;
        SkMatrix plainMatrix = SkMatrix::Scale(sx, sy);
        auto plain = brush(plainMatrix);
        float ox = -z.l() * sx, oy = -z.t() * sy;
        auto pass = [&](const char *source, sk_sp<SkImageFilter> input) -> sk_sp<SkImageFilter> {
            static auto down = compile(kProgressiveDown), across = compile(kProgressiveAcross);
            SkRuntimeShaderBuilder s(source == kProgressiveDown ? down : across);
            s.uniform("blurRadius") = radius;
            s.uniform("crop") = SkV4{std::clamp(ox, 0.0f, width), std::clamp(oy, 0.0f, height), std::clamp(ox + z.f(4) * sx, 0.0f, width),
                                     std::clamp(oy + z.f(5) * sy, 0.0f, height)};
            s.uniform("maskOrigin") = SkV2{ox, oy};
            s.uniform("edgeRepeat") = z.f(11) < 1 ? 1.0f : 0.0f;
            s.child("mask") = plain;
            return SkImageFilters::RuntimeShader(s, "content", std::move(input));
        };
        blur = pass(kProgressiveDown, pass(kProgressiveAcross, nullptr));
    } else if (radius > 0) {
        float sigma = radius * 0.57735f + 0.5f;
        blur = SkImageFilters::Blur(sigma, sigma, tile, nullptr, all);
    }

    sk_sp<SkImageFilter> e = blur;
    const Tint *single = tints.size() == 1 ? &tints[0] : nullptr;
    if (noise > 0 && !progressive && !mask && single && single->kind == 0 && single->mode == SkBlendMode::kSrcOver && SkColorGetA(single->color) > 1) {
        static auto combined = compile(kCombinedNoiseTint);
        SkRuntimeShaderBuilder s(combined);
        s.child("noise") = noiseShader();
        s.uniform("noiseAlpha") = noise;
        s.uniform("tintColor") = colour((int32_t)single->color);
        e = SkImageFilters::RuntimeShader(s, "content", blur);
    } else {
        if (noise > 0) {
            auto grain = filled(noiseShader());
            if (noise < 1) {
                const float m[20] = {1, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, noise, 0};
                grain = SkImageFilters::ColorFilter(SkColorFilters::Matrix(m), grain, all);
            }
            e = blend(e, masked(grain, progressive), SkBlendMode::kSoftLight);
        }
        for (auto &t : tints) {
            if (t.kind == 1) e = blend(e, masked(filled(t.brush), progressive), t.mode);
            else if (t.kind == 2) e = blend(e, masked(SkImageFilters::ColorFilter(t.filter, e, all), progressive), t.mode);
            else if (t.mode == SkBlendMode::kDst || SkColorGetA(t.color) <= 1) continue;
            else if (progressive) e = blend(e, SkImageFilters::ColorFilter(SkColorFilters::Blend(t.color, SkBlendMode::kSrcIn), filled(progressive), all), t.mode);
            else if (t.mode == SkBlendMode::kDstIn && SkColorGetA(t.color) == 255) continue;
            else e = SkImageFilters::ColorFilter(SkColorFilters::Blend(t.color, t.mode), e, all);
        }
    }
    return mask ? blend(e, filled(mask), SkBlendMode::kDstIn) : e;
}

// HazeGlass.effect. The glass lies at (-l, -t) in the capture.
sk_sp<SkImageFilter> glassFilter(const Words &z) {
    if (!glass()) return nullptr;
    float width = z.width(), height = z.height(), sx = width / (z.r() - z.l()), sy = height / (z.b() - z.t());
    int i = 14 + 3 * z.sources();
    auto f = [&](int k) { return z.f(i + k); };
    SkRuntimeShaderBuilder s(glass());
    s.uniform("sampleSize") = SkV2{width, height};
    s.uniform("materialOrigin") = SkV2{-z.l() * sx, -z.t() * sy};
    s.uniform("materialSize") = SkV2{z.f(4) * sx, z.f(5) * sy};
    s.uniform("tintColor") = colour(z.c[i + 2]);
    int n = sizeof(kGlassUniforms) / sizeof(*kGlassUniforms);
    for (int k = 0; k < n; k++) s.uniform(kGlassUniforms[k]) = f(3 + k);
    s.uniform("cornerRadii") = SkV4{f(3 + n), f(4 + n), f(5 + n), f(6 + n)};
    // createGlassDepthInputRenderEffect: the blur mixed over the sharp picture.
    float radius = f(0), depth = f(1);
    sk_sp<SkImageFilter> input;
    if (radius > 0 && depth > 0.0001f) {
        SkRect all = SkRect::MakeWH(width, height);
        float sigma = radius * 0.57735f + 0.5f;
        input = SkImageFilters::Blur(sigma, sigma, SkTileMode::kClamp, nullptr, all);
        if (depth < 0.9999f) {
            auto faded = [&](float a, sk_sp<SkImageFilter> of) {
                const float m[20] = {1, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, a, 0};
                return SkImageFilters::ColorFilter(SkColorFilters::Matrix(m), std::move(of), all);
            };
            input = SkImageFilters::Blend(SkBlendMode::kPlus, faded(1 - depth, nullptr), faded(depth, input), all);
        }
    }
    return SkImageFilters::RuntimeShader(s, "content", input);
}

// One blur or piece of glass: the sources drawn again, through the filter. It is drawn anew with every frame, and the node
// that records it learns of the sources' changes as it does of its children's.
class Haze : public SkDrawable {
public:
    Haze(sc_player *player, const int32_t *words, size_t count) : player(player), z{std::vector<int32_t>(words, words + count)} {
        filter = z.isGlass() ? glassFilter(z) : blurFilter(z);
    }

    bool isSmall() const { return z.width() < z.r() - z.l(); }

protected:
    SkRect onGetBounds() override {
        SkRect r = SkRect::MakeLTRB(z.l(), z.t(), z.r(), z.b());
        return r.makeOffset(z.f(2), z.f(3));
    }
    void onDraw(SkCanvas *canvas) override {
        if (drawing) return;            // a source that holds its own blur would never end
        drawing = true;
        float width = z.width(), height = z.height();
        SkRect all = SkRect::MakeWH(width, height);
        canvas->save();
        canvas->translate(z.f(2), z.f(3));
        if (z.bounded()) canvas->clipRect(SkRect::MakeWH(z.f(4), z.f(5)));
        canvas->translate(z.l(), z.t());
        canvas->scale((z.r() - z.l()) / width, (z.b() - z.t()) / height);
        if (z.bounded() || z.isGlass()) canvas->clipRect(all);
        if (isSmall() && drawSmall(canvas, width, height, all)) {
            canvas->restore();
            drawing = false;
            return;
        }
        SkPaint paint;
        paint.setAlphaf(z.f(10));
        paint.setImageFilter(filter);
        canvas->saveLayer(&all, &paint);
        canvas->clipRect(all);
        drawSources(canvas, width, height);
        canvas->restore();
        canvas->restore();
        drawing = false;
    }

private:
    void drawSources(SkCanvas *canvas, float width, float height) {
        canvas->scale(width / (z.r() - z.l()), height / (z.b() - z.t()));
        canvas->translate(-z.l(), -z.t());
        if (SkColorGetA((SkColor)z.c[12]) > 0) canvas->drawColor((SkColor)z.c[12]);
        for (int i = 0; i < z.sources(); i++) sc::drawLayerAt(player, canvas, z.c[14 + 3 * i], z.f(15 + 3 * i), z.f(16 + 3 * i));
    }
    // A smaller input is filtered at its own size and the result drawn larger, as Android's Haze does. Under a scaled matrix
    // Skia would filter every pixel of the window. False where the canvas has no surfaces to give (a recording).
    bool drawSmall(SkCanvas *canvas, float width, float height, const SkRect &all) {
        SkImageInfo info = canvas->imageInfo().makeWH((int)std::ceil(width), (int)std::ceil(height)).makeAlphaType(kPremul_SkAlphaType);
        if (info.isEmpty()) return false;
        auto input = canvas->makeSurface(info), output = canvas->makeSurface(info);
        if (!input || !output) return false;
        input->getCanvas()->clear(SK_ColorTRANSPARENT);
        input->getCanvas()->clipRect(all);
        drawSources(input->getCanvas(), width, height);
        output->getCanvas()->clear(SK_ColorTRANSPARENT);
        SkPaint filtered;
        filtered.setImageFilter(filter);
        output->getCanvas()->clipRect(all);
        output->getCanvas()->saveLayer(&all, &filtered);
        output->getCanvas()->drawImage(input->makeImageSnapshot(), 0, 0);
        output->getCanvas()->restore();
        SkPaint paint;
        paint.setAlphaf(z.f(10));
        canvas->drawImageRect(output->makeImageSnapshot(), all, all, SkSamplingOptions(SkFilterMode::kLinear), &paint, SkCanvas::kStrict_SrcRectConstraint);
        return true;
    }

    sc_player *player;
    Words z;
    sk_sp<SkImageFilter> filter;
    bool drawing = false;
};
}  // namespace

void sc_glass_shaders(const char *glass, const char *rim) { glassSource[0] = glass; glassSource[1] = rim; }

namespace sc {
// HazeBlur.android.swift writes the words: kind, decal, width, height, largest radius (pixels), then the mask.
// Android blurs with BlurShaders.kt; here the haze's two passes do it, with the mask's alpha as the strength.
sk_sp<SkImageFilter> progressiveLayerBlur(const int32_t *c, sk_sp<SkImageFilter> input) {
    static auto down = compile(kProgressiveDown), across = compile(kProgressiveAcross);
    auto g = [&](int k) { return f(c[k]); };
    int kind = c[0];
    bool decal = c[1] != 0;
    float width = g(2), height = g(3), radius = std::min(g(4), 150.0f);
    auto alpha = [](float a) { return SkColorSetA(SK_ColorBLACK, (U8CPU)std::lround(std::clamp(a, 0.0f, 1.0f) * 255)); };
    sk_sp<SkShader> mask;
    if (kind == 0) {            // start and end at 5..8, their strengths at 9 and 10
        SkPoint pts[2] = {{g(5), g(6)}, {g(7), g(8)}};
        SkColor colors[2] = {alpha(g(9)), alpha(g(10))};
        mask = SkGradientShader::MakeLinear(pts, colors, nullptr, 2, SkTileMode::kClamp);
    } else if (kind == 1 || kind == 2) {      // sixteen strengths, then their places
        int from = kind == 1 ? 9 : 8;
        SkColor colors[16];
        float stops[16];
        for (int k = 0; k < 16; k++) { colors[k] = alpha(g(from + k)); stops[k] = g(from + 16 + k); }
        SkPoint pts[2] = {{g(5), g(6)}, {g(7), g(8)}};
        mask = kind == 1 ? SkGradientShader::MakeLinear(pts, colors, stops, 16, SkTileMode::kClamp)
                         : SkGradientShader::MakeRadial(pts[0], std::max(g(7), 0.01f), colors, stops, 16, SkTileMode::kClamp);
    } else if (c[7] != 3) {     // a gradient as drawn; a picture as mask blurs everywhere
        mask = gradient(c + 6, SkMatrix::I());
    }
    if (!mask) mask = SkShaders::Color(SK_ColorBLACK);
    float out = decal ? radius : 0;       // beyond a decal edge there is nothing, which fades what is near it
    auto pass = [&](const sk_sp<SkRuntimeEffect> &effect, sk_sp<SkImageFilter> from) {
        SkRuntimeShaderBuilder s(effect);
        s.uniform("blurRadius") = radius;
        s.uniform("crop") = SkV4{-out, -out, width + out, height + out};
        s.uniform("maskOrigin") = SkV2{0, 0};
        s.uniform("edgeRepeat") = 0.0f;
        s.child("mask") = mask;
        return SkImageFilters::RuntimeShader(s, "content", std::move(from));
    };
    return pass(down, pass(across, std::move(input)));
}

bool drawHaze(sc_player *player, SkCanvas *canvas, const int32_t *words, size_t count) {
    auto haze = sk_make_sp<Haze>(player, words, count);
    canvas->drawDrawable(haze.get());
    return haze->isSmall();
}
// HazeGlass.drawRim: light and lines along the edge, over the content.
void drawHazeRim(SkCanvas *canvas, const int32_t *c) {
    if (!rim()) return;
    auto f = [&](int k) { return sc::f(c[k]); };
    SkRuntimeShaderBuilder s(rim());
    float w = f(5), h = f(6);
    s.uniform("sampleSize") = SkV2{w, h};
    s.uniform("materialOrigin") = SkV2{0, 0};
    s.uniform("materialSize") = SkV2{w, h};
    s.uniform("edgeShadow") = colour(c[3]);
    s.uniform("edgeOutline") = colour(c[4]);
    s.uniform("lightPosition") = SkV2{f(7), f(8)};
    s.uniform("cornerRadii") = SkV4{f(9), f(10), f(11), f(12)};
    int n = sizeof(kRimUniforms) / sizeof(*kRimUniforms);
    for (int k = 0; k < n; k++) s.uniform(kRimUniforms[k]) = f(13 + k);
    SkPaint paint;
    paint.setShader(s.makeShader());
    paint.setAlphaf(f(2));
    float out = f(20) + 1;
    canvas->save();
    canvas->translate(f(0), f(1));
    canvas->drawRect(SkRect::MakeLTRB(-out, -out, w + out, h + out), paint);
    canvas->restore();
}
}
