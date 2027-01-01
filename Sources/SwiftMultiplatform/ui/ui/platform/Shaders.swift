#if canImport(UIKit)
import Foundation
import Metal

/// MSL source compiled once at renderer init (`makeLibrary(source:)`), so no .metal resource bundle.
enum Shaders {
    /// What differs by platform in the source.
    static var options: MTLCompileOptions? { options(noClip: noClip) }
    /// `MC_GPU_S5=1`, to measure: `layerClip` and `instanceClip` return 1, so only the scissor and the stencil clip.
    static let noClip = ProcessInfo.processInfo.environment["MC_GPU_S5"] == "1"

    static func options(noClip: Bool) -> MTLCompileOptions? {
        var macros: [String: NSObject] = [:]
        #if os(tvOS)
        macros["MC_TV"] = 1 as NSNumber
        #endif
        if noClip { macros["MC_NOCLIP"] = 1 as NSNumber }
        guard !macros.isEmpty else { return nil }
        let o = MTLCompileOptions(); o.preprocessorMacros = macros; return o
    }
    static let source = """
    #include <metal_stdlib>
    using namespace metal;

    struct RectInstance  { float4 rect; float4 color; float4 color2; float4 gradient; float4 radii; float4 params; float4 m; float4 t; float4 clip; };
    struct GlyphInstance { float4 rect; float4 uv; float4 color; float4 m; float4 t; float4 clip; };
    struct LayerUniforms { float4x4 matrix; float4 clipRect; float4 clipRadii; float4 params; float4 viewport;
                           float4 aa0; float4 aa1; float4 aaRect; float4 aaRadii; };

    struct VOut {
        float4 position [[position]];
        float2 local;                 // position inside the drawn rect (points), for the shape SDF
        float2 layerPos;              // layer-local points, for the layer clip
        float2 uv;
        float2 size [[flat]];
        float4 color [[flat]];
        float4 color2 [[flat]];
        float4 gradient [[flat]];
        float4 radii [[flat]];
        float4 params [[flat]];
        float4 iclip [[flat]];
        float solid [[flat]];         // 1: wholly inside the shape, no edge to work out
    };

    // DrawScope.clipRect: antialiased box coverage in layer points (z < x = no clip).
    static float instanceClip(float2 lp, float4 c) {
    #ifdef MC_NOCLIP
        return 1.0;
    #endif
        if (c.z < c.x) return 1.0;
        float d = max(max(c.x - lp.x, lp.x - c.z), max(c.y - lp.y, lp.y - c.w));
        float w = max(fwidth(d), 1e-4);
        return saturate(0.5 - d / w);
    }

    // Layer-local points -> clip space, perspective-correct (layer matrices may include rotationX/Y).
    static float4 project(constant LayerUniforms& u, float2 p) {
        float4 c = u.matrix * float4(p, 0.0, 1.0);
        float2 px = c.xy / c.w;
        float2 ndc = float2(px.x / u.viewport.x * 2.0 - 1.0, 1.0 - px.y / u.viewport.y * 2.0);
        return float4(ndc * c.w, 0.0, c.w);
    }

    static float2 affine(float4 m, float4 t, float2 p) {
        return float2(m.x * p.x + m.z * p.y + t.x, m.y * p.x + m.w * p.y + t.y);
    }

    // Box with per-corner radii (tl, tr, br, bl), y down. Negative radius = cut (chamfered) corner.
    // style 1 = iOS continuous corners: a superellipse-like corner (p-norm 3.26) spanning 1.528 × radius,
    // which meets the edges with continuous curvature; capsules fall back to circular, as in UIKit.
    static float sdRoundRect(float2 p, float2 halfSize, float4 r, float style) {
        float rad = p.x < 0.0 ? (p.y < 0.0 ? r.x : r.w) : (p.y < 0.0 ? r.y : r.z);
        float hmin = min(halfSize.x, halfSize.y);
        float4 a = abs(r);
        if (style < 0.5 && max(max(a.x, a.y), max(a.z, a.w)) > hmin + 0.01) {
            // A corner reaches past the middle: the box, less what each corner takes off wherever that is.
            float2 b = abs(p) - halfSize;
            float d = length(max(b, 0.0)) + min(max(b.x, b.y), 0.0);
            for (int i = 0; i < 4; i++) {
                float2 s = float2(i == 1 || i == 2 ? 1.0 : -1.0, i > 1 ? 1.0 : -1.0);
                float c = abs(r[i]);
                float2 v = p * s - (halfSize - c);
                if (r[i] < 0.0) { d = max(d, (v.x + v.y - c) * 0.70710678); }
                else if (v.x > 0.0 && v.y > 0.0) { d = max(d, length(v) - c); }
            }
            return d;
        }
        if (rad < 0.0) {
            float c = min(-rad, hmin);
            float2 q = abs(p) - halfSize;
            float box = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0);
            return max(box, (q.x + q.y + c) * 0.70710678);
        }
        if (style > 0.5 && rad > 0.0 && rad * 1.528 <= hmin) {
            float e = rad * 1.528;
            float2 q = abs(p) - halfSize + e;
            float2 m = max(q, 0.0) / e;
            const float n = 3.26;
            float pn = pow(pow(m.x, n) + pow(m.y, n), 1.0 / n) * e;
            return min(max(q.x, q.y), 0.0) + pn - e;
        }
        float2 q = abs(p) - halfSize + rad;
        float d = min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - rad;
        if (style > 0.5 && rad > 0.0) {
            // Continuous capsule (no room for the squircle on the short side). Measured on UISwitch's knob: a
            // circle up to 0.6 r from the end, then a shoulder that eases into the straight side at 1.5 r,
            // 0.019 r below it at most.
            bool wide = halfSize.x >= halfSize.y;
            float along = wide ? halfSize.x - abs(p.x) : halfSize.y - abs(p.y);
            float t = along / rad, room = saturate((max(halfSize.x, halfSize.y) - rad) / (0.5 * rad));
            d += 0.019 * rad * room * smoothstep(0.5, 0.87, t) * (1.0 - smoothstep(0.8, 1.5, t));
        }
        return d;
    }

    static float coverage(float d) {
        float w = max(fwidth(d), 1e-4);          // transform-aware antialiasing
        return saturate(0.5 - d / w);
    }

    static float ownClip(float2 lp, constant LayerUniforms& u) {
        if (u.params.y < 0.5) return 1.0;
        float2 h = u.clipRect.zw * 0.5;
        return coverage(sdRoundRect(lp - (u.clipRect.xy + h), h, u.clipRadii, u.params.z));
    }

    // Antialiased ancestor clip (rounded rect of a rotated / rounded clipping ancestor), evaluated from the
    // target pixel through the ancestor's inverse affine (aa0/aa1 rows; aa0.w = on, aa1.w = corner style).
    static float aaClip(float2 px, constant LayerUniforms& u) {
        if (u.aa0.w < 0.5) return 1.0;
        float2 lp = float2(dot(u.aa0.xyz, float3(px, 1.0)), dot(u.aa1.xyz, float3(px, 1.0)));
        float2 h = u.aaRect.zw * 0.5;
        return coverage(sdRoundRect(lp - (u.aaRect.xy + h), h, u.aaRadii, u.aa1.w));
    }

    static float layerClip(float2 lp, float2 px, constant LayerUniforms& u) {
    #ifdef MC_NOCLIP
        return 1.0;
    #endif
        return ownClip(lp, u) * aaClip(px, u);
    }

    // Gradient code: kind (1 linear, 2 radial, 3 sweep) + 4 × tile (clamp, repeated, mirror, decal)
    // + 16 × (ramp row + 1). g: linear = axis start/end (unit); radial/sweep = center (unit), radius (pt).
    static float4 evalGradient(float code, float4 c1, float4 c2, float4 g, float2 unit, float2 size,
                               texture2d<float> ramp) {
        int ic = int(code + 0.5);
        int kind = ic & 3, tile = (ic >> 2) & 3, row = (ic >> 4) - 1;
        float2 local = unit * size;
        float t;
        if (kind == 1) {
            float2 a = g.xy * size, b = g.zw * size;
            t = dot(local - a, b - a) / max(dot(b - a, b - a), 1e-6);
        } else if (kind == 2) {
            float r = g.z > 0.0 ? g.z : 0.5 * min(size.x, size.y);
            t = length(local - g.xy * size) / max(r, 1e-4);
        } else {
            float2 d = local - g.xy * size;
            t = fract(atan2(d.y, d.x) / 6.28318530718 + 1.0);
        }
        if (tile == 0) t = saturate(t);
        else if (tile == 1) t = fract(t);
        else if (tile == 2) t = 1.0 - abs(fract(t * 0.5) * 2.0 - 1.0);
        else if (t < 0.0 || t > 1.0) return float4(0.0);
        if (row < 0) return mix(c1, c2, t);
        constexpr sampler rs(address::clamp_to_edge, filter::linear);
        return ramp.sample(rs, float2(t * (255.0 / 256.0) + 0.5 / 256.0, (float(row) + 0.5) / float(ramp.get_height())));
    }

    // A filled shape in eleven quads, so that the pixels well inside it need no distance to its edge: three solid bands
    // (the middle over the whole width, above and below it between the corners), four sides and four corners.
    // Column and row of each quad's first and last cut; cuts are 0 outer, 1 edge, 2 corner, 3 corner, 4 edge, 5 outer.
    constant uchar4 rectQuads[11] = {
        uchar4(1, 2, 4, 3), uchar4(2, 1, 3, 2), uchar4(2, 3, 3, 4),
        uchar4(0, 2, 1, 3), uchar4(4, 2, 5, 3), uchar4(2, 0, 3, 1), uchar4(2, 4, 3, 5),
        uchar4(0, 0, 2, 2), uchar4(3, 0, 5, 2), uchar4(0, 3, 2, 5), uchar4(3, 3, 5, 5) };
    constant uchar rectCorners[6] = { 0, 1, 2, 2, 1, 3 };

    // Vertex `v` in points from the shape's corner: 0 to 65 all eleven quads, 66 to 83 only the inside, 84 to 131 only the rest.
    // An outline has no inside: its sides and corners reach as far in as it does.
    // A shape that is small, turned or soft is one quad as before and the others are empty; its "inside" is then
    // nothing and its "rest" the whole, so a wrong guess of the renderer's never shows.
    static float2 rectSplit(uint v, RectInstance r, float2 grow, constant LayerUniforms& u, thread float& solid) {
        uint c = rectCorners[v % 6];
        uint quad = v < 66 ? v / 6 : v < 84 ? (v - 66) / 6 : (v - 84) / 6 + 3;
        uint whole = v < 66 ? 0 : v < 84 ? 11 : 3;
        float2 corner = float2(c & 1, c >> 1), size = r.rect.zw;
        solid = 0.0;
        bool straight = r.m.y == 0.0 && r.m.z == 0.0 && u.matrix[0].y == 0.0 && u.matrix[1].x == 0.0
            && u.matrix[0].w == 0.0 && u.matrix[1].w == 0.0 && r.params.z == 0.0;
        if (straight) {
            float2 px = abs(float2(r.m.x * u.matrix[0].x, r.m.w * u.matrix[1].y) / u.matrix[3].w);     // pixels a point
            float edge = 1.5 / max(min(px.x, px.y), 1e-4);
            float4 a = abs(r.radii);
            float bend = max(max(a.x, a.y), max(a.z, a.w)) * (r.params.w > 0.5 ? 1.53 : 1.0);
            bool outline = r.params.x > 0.0;
            float inset = max(bend, outline ? r.params.x + edge : edge) + edge;
            float2 middle = size - 2.0 * inset;
            if (min(middle.x * px.x, middle.y * px.y) >= 8.0) {
                if (outline && quad < 3) return -grow;
                uchar4 q = rectQuads[quad];
                uint2 cut = uint2(c & 1 ? q.z : q.x, c >> 1 ? q.w : q.y);
                float side = outline ? inset : edge;
                float3 lowX = float3(-grow.x, side, inset), lowY = float3(-grow.y, side, inset);
                solid = quad < 3 ? 1.0 : 0.0;
                return float2(cut.x < 3 ? lowX[cut.x] : size.x - lowX[5 - cut.x], cut.y < 3 ? lowY[cut.y] : size.y - lowY[5 - cut.y]);
            }
        }
        return quad == whole ? corner * (size + 2.0 * grow) - grow : -grow;
    }

    // Vertices 0 to 3: the shape as one quad (a strip). From 4 on: in parts (triangles).
    vertex VOut rectVertex(uint vid [[vertex_id]], uint iid [[instance_id]],
                           const device RectInstance* inst [[buffer(0)]],
                           constant LayerUniforms& u [[buffer(1)]]) {
        RectInstance r = inst[iid];
        float2 corner = float2(vid & 1, vid >> 1);
        float soft = r.params.z;
        // Room for a soft edge outside the shape, and for the outer half of a hard one's antialiasing. A shadow (soft < 0) is cut at its box.
        float2 grow = float2(soft > 0.0 ? soft : (soft < 0.0 ? 0.0 : 1.0));
        float solid = 0.0;
        float2 local = vid < 4 ? corner * (r.rect.zw + 2.0 * grow) - grow : rectSplit(vid - 4, r, grow, u, solid);
        float2 lp = affine(r.m, r.t, r.rect.xy + local);
        VOut o;
        o.solid = solid;
        o.position = project(u, lp);
        o.local = local;
        o.layerPos = lp;
        o.uv = local / max(r.rect.zw, float2(1e-4));
        o.size = r.rect.zw;
        o.color = r.color; o.color2 = r.color2; o.gradient = r.gradient; o.radii = r.radii; o.params = r.params;
        o.iclip = r.clip;
        return o;
    }

    // `MC_GPU_S4=1`, to measure: a square box as one quad of its own size, coloured by `solidFragment` (no smoothed edge).
    vertex VOut boxVertex(uint vid [[vertex_id]], uint iid [[instance_id]],
                          const device RectInstance* inst [[buffer(0)]],
                          constant LayerUniforms& u [[buffer(1)]]) {
        RectInstance r = inst[iid];
        VOut o = {};
        o.position = project(u, affine(r.m, r.t, r.rect.xy + float2(vid & 1, vid >> 1) * r.rect.zw));
        o.color = r.color;
        return o;
    }

    static float shGauss(float x, float s) { return exp(-(x * x) / (2.0 * s * s)) / (2.50662827463 * s); }
    static float2 shErf(float2 x) {
        float2 s = sign(x), a = abs(x);
        float2 t = 1.0 + (0.278393 + (0.230389 + 0.078108 * (a * a)) * a) * a;
        t *= t;
        return s - s / (t * t);
    }
    // How much of a Gaussian centred on x lies between a and b.
    static float shSpan(float x, float a, float b, float sigma) {
        float2 i = shErf((float2(b, a) - x) * (0.70710678 / sigma));
        return 0.5 * (i.x - i.y);
    }

    // A rounded rectangle of half size h and corner radius r, blurred by a Gaussian, at p from its centre: the straight band
    // in closed form, the two bands of the corners by 8-point Gauss-Legendre over the corner's angle. Within 1/255.
    static float shRoundRect(float2 p, float2 h, float r, float sigma) {
        if (h.x <= 0.0 || h.y <= 0.0) return 0.0;
        r = clamp(r, 0.0, min(h.x, h.y));
        float straight = h.y - r;
        float v = shSpan(p.x, -h.x, h.x, sigma) * shSpan(p.y, -straight, straight, sigma);
        if (r <= 0.0) return v;
        const float node[4] = { 0.1834346425, 0.5255324099, 0.7966664774, 0.9602898565 };
        const float weight[4] = { 0.3626837834, 0.3137066459, 0.2223810345, 0.1012285363 };
        for (int side = 0; side < 2; side++) {
            float y = side == 0 ? p.y : -p.y;
            float lo = clamp((y - 3.0 * sigma - straight) / r, 0.0, 1.0), hi = clamp((y + 3.0 * sigma - straight) / r, 0.0, 1.0);
            if (hi <= lo) continue;
            float from = asin(lo), to = asin(hi), mid = 0.5 * (from + to), half_ = 0.5 * (to - from);
            for (int i = 0; i < 8; i++) {
                float angle = mid + half_ * (i < 4 ? node[i] : -node[i - 4]);
                float c = cos(angle), w = h.x - r + r * c;
                v += weight[i & 3] * half_ * r * c * shGauss(y - straight - r * sin(angle), sigma) * shSpan(p.x, -w, w, sigma);
            }
        }
        return v;
    }

    // Compose's drop and inner shadows of a rectangle with one corner radius (ShadowRenderer.swift). params.z is -sigma.
    // Drop (radii.w 0): the box lies params.x inside the drawn rectangle, which crops it, and radii.x is its corner.
    // Inner (radii.w 1): inside the drawn shape, what the blurred hole leaves; the hole is the shape shrunk by params.x and
    // moved by radii.yz.
    static float shadowCover(float2 p, float2 h, float4 radii, float4 params) {
        float sigma = -params.z, corner = radii.x;
        if (radii.w < 0.5) return shRoundRect(p, h - params.x, corner, sigma);
        float shape = coverage(sdRoundRect(p, h, float4(corner), params.w));
        float2 hole = max(h - params.x, float2(0.0)), q = p - radii.yz;
        float inside = sigma < 0.01
            ? (min(hole.x, hole.y) > 0.0 ? coverage(sdRoundRect(q, hole, float4(min(corner, min(hole.x, hole.y))), 0.0)) : 0.0)
            : shRoundRect(q, hole, corner, sigma);
        return shape * (1.0 - inside);
    }

    // `apart` (the Porter-Duff modes that need it): the colour without the pixel's coverage, which `cover` gets.
    static float4 rectShade(VOut in, constant LayerUniforms& u, texture2d<float> ramp, bool apart, thread float& cover) {
        // Well inside a shape that nothing clips, in one colour: no more to work out.
        if (in.solid > 0.5 && in.params.y < 0.5 && u.params.y < 0.5 && u.aa0.w < 0.5 && in.iclip.z < in.iclip.x) {
            cover = 1.0;
            float a = in.color.a * u.params.x;
            return float4(in.color.rgb * a, a);
        }
        float2 h = in.size * 0.5;
        float stroke = in.params.x, soft = in.params.z;
        float d = soft < 0.0 || in.solid > 0.5 ? 0.0 : sdRoundRect(in.local - h, h, in.radii, in.params.w);
        float cov;
        if (in.solid > 0.5) {
            cov = 1.0;
        } else if (soft < 0.0) {
            cov = shadowCover(in.local - h, h, in.radii, in.params);
        } else if (soft > 0.0) {
            cov = 1.0 - smoothstep(-soft * 0.5, soft, d);     // soft shadow falloff
        } else if (stroke > 0.0) {
            cov = coverage(abs(d + stroke * 0.5) - stroke * 0.5);
        } else {
            cov = coverage(d);
        }
        float4 c = in.color;
        if (in.params.y > 0.5) c = evalGradient(in.params.y, in.color, in.color2, in.gradient, in.uv, in.size, ramp);
        float alpha;
        if (apart) {
            cover = cov * layerClip(in.layerPos, in.position.xy, u) * instanceClip(in.layerPos, in.iclip);
            if (cover <= 0.0) discard_fragment();
            alpha = c.a * u.params.x;
        } else {
            alpha = c.a * cov * u.params.x * layerClip(in.layerPos, in.position.xy, u) * instanceClip(in.layerPos, in.iclip);
            if (alpha <= 0.001) discard_fragment();
        }
        return float4(c.rgb * alpha, alpha);
    }

    vertex VOut glyphVertex(uint vid [[vertex_id]], uint iid [[instance_id]],
                            const device GlyphInstance* inst [[buffer(0)]],
                            constant LayerUniforms& u [[buffer(1)]]) {
        GlyphInstance g = inst[iid];
        float2 corner = float2(vid & 1, vid >> 1);
        float2 lp = affine(g.m, g.t, g.rect.xy + corner * g.rect.zw);
        VOut o;
        o.position = project(u, lp);
        o.local = corner * g.rect.zw;
        o.layerPos = lp;
        o.uv = mix(g.uv.xy, g.uv.zw, corner);
        o.size = g.rect.zw;
        o.color = g.color;
        o.color2 = 0; o.gradient = 0; o.radii = 0; o.params = 0; o.solid = 0;
        o.iclip = g.clip;
        return o;
    }

    static float4 glyphShade(VOut in, texture2d<float> atlas, constant LayerUniforms& u, bool apart, thread float& cover) {
        constexpr sampler s(address::clamp_to_edge, filter::linear);
        float cov = atlas.sample(s, in.uv).r;
        // Plain coverage for every color: UIKit's text is the same pixel by pixel, white on black included.
        float a;
        if (apart) {
            cover = cov * layerClip(in.layerPos, in.position.xy, u) * instanceClip(in.layerPos, in.iclip);
            if (cover <= 0.0) discard_fragment();
            a = in.color.a * u.params.x;
        } else {
            a = cov * in.color.a * u.params.x * layerClip(in.layerPos, in.position.xy, u)
                * instanceClip(in.layerPos, in.iclip);
            if (a <= 0.002) discard_fragment();
        }
        return float4(in.color.rgb * a, a);
    }

    struct ImageInstance { float4 rect; float4 uv; float4 color; float4 params; float4 cm0; float4 cm1; float4 cm2; float4 cm3; float4 cmOff; float4 m; float4 t; float4 clip; };

    struct VImg {
        float4 position [[position]];
        float2 layerPos;
        float2 uv;
        float2 unit;                  // 0...1 across the quad (mask gradients)
        float4 color [[flat]];
        float4 params [[flat]];
        float4 cm0 [[flat]];
        float4 cm1 [[flat]];
        float4 cm2 [[flat]];
        float4 cm3 [[flat]];
        float4 cmOff [[flat]];
        float4 iclip [[flat]];
    };

    vertex VImg imageVertex(uint vid [[vertex_id]], uint iid [[instance_id]],
                            const device ImageInstance* inst [[buffer(0)]],
                            constant LayerUniforms& u [[buffer(1)]]) {
        ImageInstance g = inst[iid];
        float2 corner = float2(vid & 1, vid >> 1);
        float2 lp = affine(g.m, g.t, g.rect.xy + corner * g.rect.zw);
        VImg o;
        o.position = project(u, lp);
        o.layerPos = lp;
        o.uv = mix(g.uv.xy, g.uv.zw, corner);
        o.unit = corner;
        o.color = g.color; o.params = g.params;
        o.cm0 = g.cm0; o.cm1 = g.cm1; o.cm2 = g.cm2; o.cm3 = g.cm3; o.cmOff = g.cmOff;
        o.iclip = g.clip;
        return o;
    }

    static float4 imageShade(VImg in, texture2d<float> tex, constant LayerUniforms& u, texture2d<float> ramp, bool apart, thread float& cover) {
        constexpr sampler lin(address::clamp_to_edge, filter::linear, mip_filter::linear);
        constexpr sampler near(address::clamp_to_edge, filter::nearest);
        // A tiled brush with too many tiles to draw one by one: the sampler repeats (params.w 1) or mirrors (2).
        constexpr sampler linR(address::repeat, filter::linear, mip_filter::linear);
        constexpr sampler nearR(address::repeat, filter::nearest);
        constexpr sampler linM(address::mirrored_repeat, filter::linear, mip_filter::linear);
        constexpr sampler nearM(address::mirrored_repeat, filter::nearest);
        bool n = in.params.z > 0.5;
        float4 s = in.params.w > 1.5 ? (n ? tex.sample(nearM, in.uv) : tex.sample(linM, in.uv))
                 : in.params.w > 0.5 ? (n ? tex.sample(nearR, in.uv) : tex.sample(linR, in.uv))
                 : n ? tex.sample(near, in.uv) : tex.sample(lin, in.uv);
        float4 c;
        if (in.params.x > 0.5) {
            float4 col = in.color;
            if (in.params.y > 0.5) col = evalGradient(in.params.y, in.color, in.cm0, in.cm1, in.unit, in.cm2.xy, ramp);
            c = float4(col.rgb * col.a, col.a) * (apart ? 1.0 : s.r);
        } else {
            c = s;
            if (in.params.y > 0.5) {
                float a = c.a;
                float4 v = float4(a > 0.0 ? c.rgb / a : float3(0.0), a);
                float4 o = saturate(float4(dot(in.cm0, v), dot(in.cm1, v), dot(in.cm2, v), dot(in.cm3, v)) + in.cmOff);
                c = float4(o.rgb * o.a, o.a);
            }
            c *= in.color.a;
        }
        if (apart) {
            cover = (in.params.x > 0.5 ? s.r : 1.0) * layerClip(in.layerPos, in.position.xy, u) * instanceClip(in.layerPos, in.iclip);
            if (cover <= 0.0) discard_fragment();
            return c * u.params.x;
        }
        c *= u.params.x * layerClip(in.layerPos, in.position.xy, u) * instanceClip(in.layerPos, in.iclip);
        if (c.a <= 0.001) discard_fragment();
        return c;
    }

    // Fragment entry points. `...FragmentFB` read the destination (Apple GPU framebuffer fetch) for the
    // advanced blend modes; the pipeline using them has fixed-function blending off.
    fragment float4 rectFragment(VOut in [[stage_in]], constant LayerUniforms& u [[buffer(0)]],
                                 texture2d<float> ramp [[texture(1)]]) { float k; return rectShade(in, u, ramp, false, k); }
    // A filled box in one colour with one circular corner radius that nothing clips (MetalRenderer.isPlain): what most shapes are.
    // rectShade's picture without its questions.
    fragment float4 plainFragment(VOut in [[stage_in]], constant LayerUniforms& u [[buffer(0)]]) {
        float2 h = in.size * 0.5;
        float2 q = abs(in.local - h) - h + in.radii.x;
        float d = min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - in.radii.x;
        float a = in.color.a * u.params.x * (in.solid > 0.5 ? 1.0 : coverage(d));
        return float4(in.color.rgb * a, a);
    }
    // The inside of a large opaque shape, drawn without blending: the GPU skips what lies under it (MetalRenderer.drawOpaque).
    fragment float4 solidFragment(VOut in [[stage_in]]) { return float4(in.color.rgb, 1.0); }
    // glyphFragment for text that nothing clips.
    fragment float4 plainGlyphFragment(VOut in [[stage_in]], texture2d<float> atlas [[texture(0)]],
                                       constant LayerUniforms& u [[buffer(0)]]) {
        constexpr sampler s(address::clamp_to_edge, filter::linear);
        float a = atlas.sample(s, in.uv).r * in.color.a * u.params.x;
        return float4(in.color.rgb * a, a);
    }
    fragment float4 glyphFragment(VOut in [[stage_in]], texture2d<float> atlas [[texture(0)]],
                                  constant LayerUniforms& u [[buffer(0)]]) { float k; return glyphShade(in, atlas, u, false, k); }
    fragment float4 imageFragment(VImg in [[stage_in]], texture2d<float> tex [[texture(0)]],
                                  constant LayerUniforms& u [[buffer(0)]], texture2d<float> ramp [[texture(1)]]) {
        float k; return imageShade(in, tex, u, ramp, false, k);
    }

    struct MeshVertexIn { float2 position; float2 texture; float4 color; };
    struct MeshU { float4 color; float4 color2; float4 gradient; float4 params; float4 clip; };
    struct VMesh { float4 position [[position]]; float2 layerPos; float2 texture; float4 color; };

    vertex VMesh meshVertex(uint vid [[vertex_id]], const device MeshVertexIn* v [[buffer(0)]],
                            constant LayerUniforms& u [[buffer(1)]]) {
        VMesh o;
        o.position = project(u, v[vid].position);
        o.layerPos = v[vid].position;
        o.texture = v[vid].texture;
        o.color = v[vid].color;
        return o;
    }

    // The corner colours times the paint's shader, premultiplied; no antialiasing, as Skia's drawVertices.
    static float4 meshShade(VMesh in, constant MeshU& m, constant LayerUniforms& u, texture2d<float> ramp, bool apart, thread float& cover) {
        float4 c = in.color;
        if (m.params.x > 0.5) {
            float4 g = evalGradient(m.params.x, m.color, m.color2, m.gradient, in.texture, m.params.yz, ramp);
            c *= float4(g.rgb * g.a, g.a);
        }
        if (apart) {
            cover = layerClip(in.layerPos, in.position.xy, u) * instanceClip(in.layerPos, m.clip);
            if (cover <= 0.0) discard_fragment();
            return c * (m.params.w * u.params.x);
        }
        return c * (m.params.w * u.params.x * layerClip(in.layerPos, in.position.xy, u) * instanceClip(in.layerPos, m.clip));
    }
    fragment float4 meshFragment(VMesh in [[stage_in]], constant LayerUniforms& u [[buffer(0)]],
                                 constant MeshU& m [[buffer(1)]], texture2d<float> ramp [[texture(1)]]) {
        float k; return meshShade(in, m, u, ramp, false, k);
    }

    // W3C compositing (premultiplied in/out). m = BlendMode.gpuCode, 15...28.
    static float lumOf(float3 c) { return dot(c, float3(0.3, 0.59, 0.11)); }
    static float3 clipColor(float3 c) {
        float l = lumOf(c), n = min(c.r, min(c.g, c.b)), x = max(c.r, max(c.g, c.b));
        if (n < 0.0) c = l + (c - l) * l / max(l - n, 1e-5);
        if (x > 1.0) c = l + (c - l) * (1.0 - l) / max(x - l, 1e-5);
        return c;
    }
    static float3 setLum(float3 c, float l) { return clipColor(c + (l - lumOf(c))); }
    static float satOf(float3 c) { return max(c.r, max(c.g, c.b)) - min(c.r, min(c.g, c.b)); }
    static float3 setSat(float3 c, float s) {
        float x = max(c.r, max(c.g, c.b)), n = min(c.r, min(c.g, c.b));
        return x > n ? (c - n) * s / (x - n) : float3(0.0);
    }
    static float softD(float b) { return b <= 0.25 ? ((16.0 * b - 12.0) * b + 4.0) * b : sqrt(b); }
    static float3 vibrant(float3 b, float3 k) {
        return saturate(k.x * dot(b, float3(0.2126, 0.7152, 0.0722)) + k.y * b + k.z);
    }
    static float3 blendRGB(int m, float3 s, float3 b) {
        switch (m) {
        case 15: return select(1.0 - 2.0 * (1.0 - s) * (1.0 - b), 2.0 * s * b, b <= 0.5);          // overlay
        case 16: return min(s, b);
        case 17: return max(s, b);
        case 18: return select(select(min(1.0, b / max(1.0 - s, 1e-5)), float3(1.0), s >= 1.0), float3(0.0), b <= 0.0);
        case 19: return select(select(1.0 - min(1.0, (1.0 - b) / max(s, 1e-5)), float3(0.0), s <= 0.0), float3(1.0), b >= 1.0);
        case 20: return select(1.0 - 2.0 * (1.0 - s) * (1.0 - b), 2.0 * s * b, s <= 0.5);          // hardlight
        case 21: {
            float3 d = float3(softD(b.r), softD(b.g), softD(b.b));
            return select(b + (2.0 * s - 1.0) * (d - b), b - (1.0 - 2.0 * s) * b * (1.0 - b), s <= 0.5);
        }
        case 22: return abs(s - b);
        case 23: return s + b - 2.0 * s * b;
        case 24: return s * b;
        case 25: return setLum(setSat(s, satOf(b)), lumOf(b));
        case 26: return setLum(setSat(b, satOf(s)), lumOf(b));
        case 27: return setLum(s, lumOf(b));
        case 28: return setLum(b, lumOf(s));
        // Vibrancy: the backdrop through a color matrix (luminance·x + color·y + z), fitted to SwiftUI's hierarchical
        // styles over its materials, iOS 26.5. 29...31 dark primary, secondary, tertiary; 32...34 light.
        case 29: return vibrant(b, float3(-1.301, 1.811, 0.492));
        case 30: return vibrant(b, float3(-0.557, 1.385, 0.175));
        case 31: return vibrant(b, float3(-0.123, 1.095, 0.118));
        case 32: return vibrant(b, float3(-1.605, 2.003, 0.040));
        case 33: return vibrant(b, float3(-0.535, 1.398, -0.013));
        case 34: return vibrant(b, float3(-0.232, 1.246, -0.090));
        default: return s;
        }
    }
    static float4 blendAdvanced(float4 src, float4 dst, int m) {
        float sa = src.a, da = dst.a;
        float3 cs = sa > 0.0 ? src.rgb / sa : float3(0.0);
        float3 cb = da > 0.0 ? dst.rgb / da : float3(0.0);
        float3 rgb = (1.0 - da) * src.rgb + (1.0 - sa) * dst.rgb + sa * da * blendRGB(m, cs, cb);
        return float4(rgb, sa + da - sa * da);
    }
    // The Porter-Duff modes (codes 1...14, premultiplied), the rest as `blendAdvanced`.
    static float4 porterDuff(float4 src, float4 dst, int m) {
        float4 r;
        switch (m) {
        case 1: r = float4(0.0); break;
        case 2: r = src; break;
        case 3: r = dst; break;
        case 4: r = src * (1.0 - dst.a) + dst; break;
        case 5: r = src * dst.a; break;
        case 6: r = dst * src.a; break;
        case 7: r = src * (1.0 - dst.a); break;
        case 8: r = dst * (1.0 - src.a); break;
        case 9: r = src * dst.a + dst * (1.0 - src.a); break;
        case 10: r = src * (1.0 - dst.a) + dst * src.a; break;
        case 11: r = src * (1.0 - dst.a) + dst * (1.0 - src.a); break;
        case 12: r = min(src + dst, float4(1.0)); break;
        case 13: r = src * dst; break;
        case 14: r = src + dst - src * dst; break;
        default: r = blendAdvanced(src, dst, m); break;
        }
        return r;
    }
    // Clear, src, srcIn, dstIn, srcOut, dstAtop and modulate change what is under a see-through source, and an edge can't be
    // folded into their source alpha: the result is mixed in by the coverage (`BlendPipelines.make` sends them here).
    static bool apartMode(int m) { return m < 15; }
    static float4 blendDraw(float4 src, float4 dst, int m, float cover) {
        return apartMode(m) ? mix(dst, porterDuff(src, dst, m), cover) : blendAdvanced(src, dst, m);
    }
    fragment float4 rectFragmentFB(VOut in [[stage_in]], constant LayerUniforms& u [[buffer(0)]],
                                   texture2d<float> ramp [[texture(1)]], float4 dst [[color(0)]]) {
        int m = int(u.viewport.z + 0.5);
        float k = 1.0;
        float4 src = rectShade(in, u, ramp, apartMode(m), k);
        return blendDraw(src, dst, m, k);
    }
    fragment float4 glyphFragmentFB(VOut in [[stage_in]], texture2d<float> atlas [[texture(0)]],
                                    constant LayerUniforms& u [[buffer(0)]], float4 dst [[color(0)]]) {
        int m = int(u.viewport.z + 0.5);
        float k = 1.0;
        float4 src = glyphShade(in, atlas, u, apartMode(m), k);
        return blendDraw(src, dst, m, k);
    }
    fragment float4 imageFragmentFB(VImg in [[stage_in]], texture2d<float> tex [[texture(0)]],
                                    constant LayerUniforms& u [[buffer(0)]], texture2d<float> ramp [[texture(1)]],
                                    float4 dst [[color(0)]]) {
        int m = int(u.viewport.z + 0.5);
        float k = 1.0;
        float4 src = imageShade(in, tex, u, ramp, apartMode(m), k);
        return blendDraw(src, dst, m, k);
    }

    fragment float4 meshFragmentFB(VMesh in [[stage_in]], constant LayerUniforms& u [[buffer(0)]],
                                   constant MeshU& m [[buffer(1)]], texture2d<float> ramp [[texture(1)]], float4 dst [[color(0)]]) {
        int code = int(u.viewport.z + 0.5);
        float k = 1.0;
        float4 src = meshShade(in, m, u, ramp, apartMode(code), k);
        return blendDraw(src, dst, code, k);
    }
    // Vibrancy where the destination can't be read (the simulator): out = z + m·backdrop with fixed-function blending,
    // exact for grays, without the extra saturation of colors.
    static float4 vibrantPlain(float a, int m) {
        float2 k = m == 29 ? float2(0.510, 0.492) : m == 30 ? float2(0.828, 0.175) : m == 31 ? float2(0.972, 0.118)
                 : m == 32 ? float2(0.398, 0.040) : m == 33 ? float2(0.850, 0.0) : float2(0.920, 0.0);
        return float4(float3(k.y * a), (1.0 - k.x) * a);
    }
    fragment float4 rectFragmentV(VOut in [[stage_in]], constant LayerUniforms& u [[buffer(0)]],
                                  texture2d<float> ramp [[texture(1)]]) {
        float k; return vibrantPlain(rectShade(in, u, ramp, false, k).a, int(u.viewport.z + 0.5));
    }
    fragment float4 glyphFragmentV(VOut in [[stage_in]], texture2d<float> atlas [[texture(0)]],
                                   constant LayerUniforms& u [[buffer(0)]]) {
        float k; return vibrantPlain(glyphShade(in, atlas, u, false, k).a, int(u.viewport.z + 0.5));
    }
    fragment float4 imageFragmentV(VImg in [[stage_in]], texture2d<float> tex [[texture(0)]],
                                   constant LayerUniforms& u [[buffer(0)]], texture2d<float> ramp [[texture(1)]]) {
        float k; return vibrantPlain(imageShade(in, tex, u, ramp, false, k).a, int(u.viewport.z + 0.5));
    }
    fragment float4 meshFragmentV(VMesh in [[stage_in]], constant LayerUniforms& u [[buffer(0)]],
                                  constant MeshU& m [[buffer(1)]], texture2d<float> ramp [[texture(1)]]) {
        float k; return vibrantPlain(meshShade(in, m, u, ramp, false, k).a, int(u.viewport.z + 0.5));
    }

    // Offscreen layer composite: premultiplied texture, layer alpha and clip.
    vertex VOut compositeVertex(uint vid [[vertex_id]], constant float4& rect [[buffer(0)]],
                                constant LayerUniforms& u [[buffer(1)]]) {
        float2 corner = float2(vid & 1, vid >> 1);
        float2 lp = rect.xy + corner * rect.zw;
        VOut o;
        o.position = project(u, lp);
        o.local = corner * rect.zw;
        o.layerPos = lp;
        o.uv = corner;
        o.size = rect.zw;
        o.color = 0; o.color2 = 0; o.gradient = 0; o.radii = 0; o.params = 0; o.solid = 0;
        o.iclip = float4(0, 0, -1, -1);
        return o;
    }

    fragment float4 compositeFragment(VOut in [[stage_in]], texture2d<float> tex [[texture(0)]],
                                      texture2d<float> mask [[texture(1)]],
                                      constant LayerUniforms& u [[buffer(0)]]) {
        constexpr sampler s(address::clamp_to_edge, filter::linear);
        float k = u.params.x * layerClip(in.layerPos, in.position.xy, u);
        if (u.params.w > 0.5) {   // generic-shape clip: coverage mask over clipRadii (x, y, w, h)
            float2 muv = (in.layerPos - u.clipRadii.xy) / max(u.clipRadii.zw, float2(1e-3));
            k *= (all(muv >= 0.0) && all(muv <= 1.0)) ? mask.sample(s, muv).r : 0.0;
        }
        float4 c = tex.sample(s, in.uv) * k;
        if (c.a <= 0.001 && u.viewport.z < 0.5) discard_fragment();
        return c;
    }

    // A layer with a blend mode: the Porter-Duff modes (codes 1...14, premultiplied) here, the rest as the draws do. The clip and
    // mask say how much of the blended result shows.
    fragment float4 compositeFragmentFB(VOut in [[stage_in]], texture2d<float> tex [[texture(0)]],
                                        texture2d<float> mask [[texture(1)]],
                                        constant LayerUniforms& u [[buffer(0)]], float4 dst [[color(0)]]) {
        constexpr sampler s(address::clamp_to_edge, filter::linear);
        float cover = layerClip(in.layerPos, in.position.xy, u);
        if (u.params.w > 0.5) {
            float2 muv = (in.layerPos - u.clipRadii.xy) / max(u.clipRadii.zw, float2(1e-3));
            cover *= (all(muv >= 0.0) && all(muv <= 1.0)) ? mask.sample(s, muv).r : 0.0;
        }
        float4 src = tex.sample(s, in.uv) * u.params.x;
        int m = int(u.viewport.z + 0.5);
        return mix(dst, porterDuff(src, dst, m), cover);
    }

    // Layer shadow (shadowElevation): ambient + spot Gaussian blur of a rounded rect, closed form
    // (Evan Wallace, "Fast rounded rectangle shadows"): exact along x via erf, 4 samples along y.
    struct ShadowU { float4 rect; float4 radii; float4 ambient; float4 spot; float4 geo; };   // geo: σa, σs, spot dy, outside only

    static float shRow(float x, float y, float sigma, float corner, float2 h) {
        float delta = min(h.y - corner - abs(y), 0.0);
        float curved = h.x - corner + sqrt(max(0.0, corner * corner - delta * delta));
        float2 integral = 0.5 + 0.5 * shErf((x + float2(-curved, curved)) * (0.70710678 / sigma));
        return integral.y - integral.x;
    }
    static float shBox(float2 p, float4 rect, float4 radii, float sigma) {
        float2 h = rect.zw * 0.5;
        p -= rect.xy + h;
        float corner = p.x < 0.0 ? (p.y < 0.0 ? radii.x : radii.w) : (p.y < 0.0 ? radii.y : radii.z);
        corner = min(abs(corner), min(h.x, h.y));
        if (sigma < 0.01) { return coverage(sdRoundRect(p, h, float4(corner), 0.0)); }
        float lo = p.y - h.y, hi = p.y + h.y;
        float start = clamp(-3.0 * sigma, lo, hi), end = clamp(3.0 * sigma, lo, hi);
        float step = (end - start) / 4.0, y = start + step * 0.5, v = 0.0;
        for (int i = 0; i < 4; i++) { v += shRow(p.x, p.y - y, sigma, corner, h) * shGauss(y, sigma) * step; y += step; }
        return v;
    }
    fragment float4 shadowFragment(VOut in [[stage_in]], constant LayerUniforms& u [[buffer(0)]],
                                   constant ShadowU& s [[buffer(1)]]) {
        // Outside only: a pixel the shape covers is left out before its blurs are worked out (they cover most of a card).
        float outside = 1.0;
        if (s.geo.w > 0.5) {
            float2 h = s.rect.zw * 0.5, p = in.layerPos - s.rect.xy - h;
            outside = 1.0 - coverage(sdRoundRect(p, h, s.radii, 0.0));      // signed and whole: cut and one-sided large corners
            if (outside <= 0.0) discard_fragment();
        }
        float a = shBox(in.layerPos, s.rect, s.radii, s.geo.x);
        float b = shBox(in.layerPos - float2(0.0, s.geo.z), s.rect, s.radii, s.geo.y);
        float4 amb = float4(s.ambient.rgb, 1.0) * s.ambient.a * a;
        float4 spot = float4(s.spot.rgb, 1.0) * s.spot.a * b;
        float4 c = (spot + amb * (1.0 - spot.a)) * u.params.x * aaClip(in.position.xy, u) * outside;
        if (c.a <= 0.001) discard_fragment();
        return c;
    }

    // Stencil clip push/pop: writes no color; discards outside the layer clip (rounded SDF or mask).
    fragment float4 clipFragment(VOut in [[stage_in]], texture2d<float> mask [[texture(1)]],
                                 constant LayerUniforms& u [[buffer(0)]]) {
        constexpr sampler s(address::clamp_to_edge, filter::linear);
        float k = ownClip(in.layerPos, u);
        if (u.params.w > 0.5) {
            float2 muv = (in.layerPos - u.clipRadii.xy) / max(u.clipRadii.zw, float2(1e-3));
            k *= (all(muv >= 0.0) && all(muv <= 1.0)) ? mask.sample(s, muv).r : 0.0;
        }
        if (k < 0.5) discard_fragment();
        return float4(0.0);
    }

    // MARK: RenderEffect passes (full-texture, fullscreen triangle, no blending)

    struct FXOut { float4 position [[position]]; };
    vertex FXOut fxVertex(uint vid [[vertex_id]]) {
        float2 p = float2((vid << 1) & 2, vid & 2);
        FXOut o; o.position = float4(p * 2.0 - 1.0, 0.0, 1.0); return o;
    }

    struct BlurU { float2 dir; int count; int mode; float4 rect; float2 dstSize; float2 pad_; float4 taps[32]; };

    // TileMode relative to the content rect r (uv): 0 clamp, 1 repeated, 2 mirror, 3 decal (sampler zero).
    static float2 fxWrap(float2 uv, float4 r, int mode, float2 texel) {
        if (mode == 3) return uv;
        float2 lo = r.xy, sz = max(r.zw - r.xy, texel);
        if (mode == 0) return clamp(uv, lo + texel * 0.5, r.zw - texel * 0.5);
        float2 t = (uv - lo) / sz;
        t = mode == 1 ? fract(t) : 1.0 - abs(fract(t * 0.5) * 2.0 - 1.0);
        return lo + clamp(t * sz, texel * 0.5, sz - texel * 0.5);
    }

    fragment float4 fxBlur(FXOut in [[stage_in]], texture2d<float> src [[texture(0)]], constant BlurU& u [[buffer(0)]]) {
        constexpr sampler s(filter::linear, address::clamp_to_zero);
        float2 texel = 1.0 / float2(src.get_width(), src.get_height());
        float2 uv = in.position.xy / u.dstSize;
        float4 sum = src.sample(s, fxWrap(uv, u.rect, u.mode, texel)) * u.taps[0].y;
        for (int i = 1; i < u.count; i++) {
            float2 d = u.dir * u.taps[i].x;
            sum += (src.sample(s, fxWrap(uv + d, u.rect, u.mode, texel)) +
                    src.sample(s, fxWrap(uv - d, u.rect, u.mode, texel))) * u.taps[i].y;
        }
        return sum;
    }

    // Compose's progressive blur (BlurShaders.kt), one direction: the radius at each pixel is maxRadius times the mask there.
    struct ProgU { float2 origin; float2 size; float2 dir; float maxRadius; float unbounded; int kind; int tile; float2 start; float2 end;
                   int count; float pad_; };    // the stops follow in a buffer of their own, as (position, share)
    static float progIntensity(float2 p, constant ProgU& u, constant float2* stops, texture2d<float> mask, float2 texel) {
        constexpr sampler s(filter::linear, address::clamp_to_edge);
        if (u.kind == 3) return clamp(mask.sample(s, (p + u.origin) * texel).a, 0.0, 1.0);
        if (u.kind == 4) {
            float2 at = (p - u.start) / max(u.end, float2(0.0001));
            for (int i = 0; i < 2; i++) {
                int mode = i == 0 ? u.tile & 255 : u.tile >> 8;
                if (mode == 1) at[i] = fract(at[i]);
                else if (mode == 2) at[i] = 1.0 - abs(fract(at[i] * 0.5) * 2.0 - 1.0);
                else if (mode == 3 && (at[i] < 0.0 || at[i] > 1.0)) return 0.0;
            }
            return clamp(mask.sample(s, at).a, 0.0, 1.0);
        }
        float t = 0.0;
        if (u.kind == 0) {
            float2 ba = u.end - u.start;
            float l = dot(ba, ba);
            t = l > 0.0 ? dot(p - u.start, ba) / l : 0.0;
        } else if (u.kind == 1) {
            t = u.end.x > 0.0 ? distance(p, u.start) / u.end.x : 0.0;
        } else {
            float2 d = p - u.start;
            t = fract(atan2(d.y, d.x) / 6.28318530718 + 1.0);
        }
        if (u.tile == 1) t = fract(t);
        else if (u.tile == 2) t = 1.0 - abs(fract(t * 0.5) * 2.0 - 1.0);
        else if (u.tile == 3 && (t < 0.0 || t > 1.0)) return 0.0;
        t = clamp(t, 0.0, 1.0);
        if (t <= stops[0].x) return stops[0].y;
        for (int i = 0; i < u.count - 1; i++) {
            float p0 = stops[i].x, p1 = stops[i + 1].x;
            if (t >= p0 && t <= p1) return mix(stops[i].y, stops[i + 1].y, clamp((t - p0) / max(p1 - p0, 0.0001), 0.0, 1.0));
        }
        return stops[u.count - 1].y;
    }
    fragment float4 fxProgressiveBlur(FXOut in [[stage_in]], texture2d<float> src [[texture(0)]],
                                      texture2d<float> mask [[texture(1)]], constant ProgU& u [[buffer(0)]],
                                      constant float2* stops [[buffer(1)]]) {
        constexpr sampler s(filter::linear, address::clamp_to_zero);
        float2 texel = 1.0 / float2(src.get_width(), src.get_height());
        float2 at = in.position.xy, coord = at - u.origin;
        float radius = u.maxRadius * progIntensity(max(coord, float2(0.0)), u, stops, mask, texel);
        float r = floor(radius);
        float4 result = src.sample(s, at * texel);
        if (r < 1.0) return result;
        float sigma = max(radius / 2.0, 1.0), k = 1.0 / (2.0 * sigma * sigma);
        float weightSum = 1.0;
        float extent = dot(u.size, u.dir), here = dot(coord, u.dir);
        for (float i = 1.0; i < 150.0; i += 2.0) {
            if (i >= r) break;
            float weightL = exp(-i * i * k), weightH = exp(-(i + 1.0) * (i + 1.0) * k);
            float weight = weightL + weightH;
            float o = i + weightH / weight;
            // Outside the layer: not fetched; decal (unbounded) still counts it, clamp renormalizes without it.
            float in1 = step(0.0, here - o) * (1.0 - step(extent, here - o));
            weightSum += weight * max(in1, u.unbounded);
            if (in1 > 0.0) result += weight * src.sample(s, (at - u.dir * o) * texel);
            float in2 = step(0.0, here + o) * (1.0 - step(extent, here + o));
            weightSum += weight * max(in2, u.unbounded);
            if (in2 > 0.0) result += weight * src.sample(s, (at + u.dir * o) * texel);
        }
        float oddWeight = exp(-r * r * k) * fmod(r, 2.0) * (1.0 - step(150.0, r));
        float in1 = step(0.0, here - r) * (1.0 - step(extent, here - r));
        weightSum += oddWeight * max(in1, u.unbounded);
        if (in1 > 0.0) result += oddWeight * src.sample(s, (at - u.dir * r) * texel);
        float in2 = step(0.0, here + r) * (1.0 - step(extent, here + r));
        weightSum += oddWeight * max(in2, u.unbounded);
        if (in2 > 0.0) result += oddWeight * src.sample(s, (at + u.dir * r) * texel);
        return result / weightSum;
    }
    fragment float4 fxDownsample(FXOut in [[stage_in]], texture2d<float> src [[texture(0)]],
                                 constant float2& dstSize [[buffer(0)]]) {
        constexpr sampler s(filter::linear, address::clamp_to_zero);
        return src.sample(s, in.position.xy / dstSize);      // bilinear at the 2×2 centre = box filter
    }

    struct ColorMatrixU { float4 r0; float4 r1; float4 r2; float4 r3; float4 off; float2 dstSize; };
    fragment float4 fxColorMatrix(FXOut in [[stage_in]], texture2d<float> src [[texture(0)]],
                                  constant ColorMatrixU& u [[buffer(0)]]) {
        constexpr sampler s(filter::linear, address::clamp_to_zero);
        float4 c = src.sample(s, in.position.xy / u.dstSize);
        float4 un = float4(c.a > 0.0 ? c.rgb / c.a : float3(0.0), c.a);
        float4 o = saturate(float4(dot(u.r0, un), dot(u.r1, un), dot(u.r2, un), dot(u.r3, un)) + u.off);
        return float4(o.rgb * o.a, o.a);
    }

    struct ShiftU { float2 delta; float2 dstSize; };
    fragment float4 fxShift(FXOut in [[stage_in]], texture2d<float> src [[texture(0)]], constant ShiftU& u [[buffer(0)]]) {
        constexpr sampler s(filter::linear, address::clamp_to_zero);
        return src.sample(s, in.position.xy / u.dstSize - u.delta);
    }

    // MARK: Liquid Glass

    // Many lenses' backdrops in one texture: each has a cell (atlas px), drawn 2 px larger so linear sampling at its edge
    // finds the edge again and never the neighbour.
    vertex FXOut fxCellVertex(uint vid [[vertex_id]], constant float4* v [[buffer(0)]]) {
        float2 p = v[0].xy - 2.0 + float2(vid & 1, vid >> 1) * (v[0].zw + 4.0);
        FXOut o; o.position = float4(p / v[1].xy * float2(2.0, -2.0) + float2(-1.0, 1.0), 0.0, 1.0); return o;
    }
    static float2 fxInCell(float2 p, float4 cell) { return clamp(p, cell.xy + 0.5, cell.xy + cell.zw - 0.5); }

    // SwiftUI's materials (iOS 26.5): what becomes of the blurred backdrop's luminance, in steps of an eighth, and how much of its colour stays. Fitted to 81
    // colours each: within 2 levels of 255. ultraThin, thin, regular, thick, bar in light mode, then in dark.
    constant float materialCurves[10][9] = {
        { 0.345, 0.427, 0.508, 0.587, 0.666, 0.743, 0.818, 0.890, 0.961 },
        { 0.557, 0.624, 0.684, 0.738, 0.787, 0.831, 0.874, 0.916, 0.959 },
        { 0.774, 0.791, 0.816, 0.848, 0.879, 0.909, 0.936, 0.955, 0.962 },
        { 0.915, 0.919, 0.928, 0.939, 0.950, 0.959, 0.966, 0.967, 0.962 },
        { 0.699, 0.762, 0.826, 0.888, 0.941, 0.981, 1.002, 0.999, 0.972 },
        { 0.121, 0.183, 0.250, 0.320, 0.390, 0.464, 0.539, 0.617, 0.694 },
        { 0.122, 0.169, 0.214, 0.255, 0.296, 0.338, 0.383, 0.432, 0.490 },
        { 0.122, 0.173, 0.208, 0.233, 0.251, 0.265, 0.280, 0.298, 0.325 },
        { 0.123, 0.142, 0.154, 0.162, 0.165, 0.164, 0.161, 0.154, 0.145 },
        { 0.075, 0.170, 0.233, 0.273, 0.293, 0.305, 0.311, 0.320, 0.342 }
    };
    constant float materialChroma[10] = { 0.549, 0.540, 0.373, 0.179, 0.274, 0.550, 0.540, 0.375, 0.181, 0.499 };
    static float3 materialColor(float3 c, int m) {
        float luma = dot(c, float3(0.2126, 0.7152, 0.0722)), t = saturate(luma) * 8.0;
        int i = min(int(t), 7);
        return saturate(mix(materialCurves[m][i], materialCurves[m][i + 1], t - float(i)) + materialChroma[m] * (c - luma));
    }

    struct CellCopyU { float4 cell; float4 from; };      // from: source px of the cell's corner, factor, 1 + material (SwiftUI's take their curve before the blur)
    fragment float4 fxCellCopy(FXOut in [[stage_in]], texture2d<float> src [[texture(0)]], constant CellCopyU& u [[buffer(0)]]) {
        constexpr sampler s(filter::linear, address::clamp_to_edge, coord::pixel);
        float f = u.from.z;
        float2 p = u.from.xy + (fxInCell(in.position.xy, u.cell) - u.cell.xy) * f;
        if (f >= 4.0) {
            // Bilinear samples, each the mean of 2 x 2 px: 2 x 2 of them for a quarter of the size, 4 x 4 for an eighth.
            int n = f >= 8.0 ? 4 : 2;
            float step = f / float(n);
            float4 sum = float4(0.0);
            for (int y = 0; y < n; y++) for (int x = 0; x < n; x++) {
                float4 q = src.sample(s, p + (float2(x, y) + 0.5) * step - f * 0.5);
                if (u.from.w > 0.5) q.rgb = materialColor(q.rgb, int(u.from.w) - 1);
                sum += q;
            }
            return sum / float(n * n);
        }
        float4 c = src.sample(s, p);
        if (u.from.w > 0.5) c.rgb = materialColor(c.rgb, int(u.from.w) - 1);
        return c;
    }

    // BlurU with rect = the cell (atlas px, w and h), dir in px.
    fragment float4 fxCellBlur(FXOut in [[stage_in]], texture2d<float> src [[texture(0)]], constant BlurU& u [[buffer(0)]]) {
        constexpr sampler s(filter::linear, address::clamp_to_edge, coord::pixel);
        float2 p = fxInCell(in.position.xy, u.rect);
        float4 sum = src.sample(s, p) * u.taps[0].y;
        for (int i = 1; i < u.count; i++) {
            float2 d = u.dir * u.taps[i].x;
            sum += (src.sample(s, fxInCell(p + d, u.rect)) + src.sample(s, fxInCell(p - d, u.rect))) * u.taps[i].y;
        }
        return sum;
    }

    // Every field float4 so 16-byte alignment makes host/Shader layout misalignment impossible.
    // rect: x, y, w, h (px); radii: tl, tr, br, bl (px);
    // shape: bezel px, refraction px, cornerStyle (1 = continuous), alpha;
    // tint: premultiplied rgba; look: saturation, highlight, dispersion, hasBackdrop (1/0);
    // region: backdrop region x, y, w, h (px); viewport: vw, vh, isDark, pxPerPt;
    // extra: lightX (px, < 0 off), lightY (px), lightIntensity, edgeFade (100 + n: n fades, see glassFade);
    // box: everything drawn on, shadow included (px); group: extra shape count, shadow opacity, shadow sigma (px), shadow
    // offset y (px); params: spacing k (px), highContrast (0/1), contentScale (> 0 = clear lens), rimWidth (pt).
    struct GlassShape { float4 rect; float4 radii; float4 tint; float4 style; };     // style.x: cornerStyle
    struct GlassU {
        float4 rect; float4 radii; float4 shape; float4 tint; float4 look; float4 region;
        float4 viewport; float4 extra; float4 box; float4 group; float4 unionParams;
        float4 material;                                                          // x: tone (0 dark ... 1 light, 2: macOS 27, < 0 off, 10 + n: material n); w: feather px
        float4 aa0; float4 aa1; float4 aaRect; float4 aaRadii;                    // as LayerUniforms'
        GlassShape more[7];
    };
    struct GlassOut { float4 position [[position]]; float2 px; };

    static float glassShapeSDF(float2 p, float4 rect, float4 radii, float style) {
        float2 h = rect.zw * 0.5;
        return sdRoundRect(p - rect.xy - h, h, radii, style);
    }
    // One distance field for all shapes: the smooth minimum rounds the crease where two of them meet.
    static float evalGlassSDF(float2 p, constant GlassU& u) {
        float d = glassShapeSDF(p, u.rect, u.radii, u.shape.z);
        int n = int(u.group.x);
        for (int i = 0; i < n; i++) {
            float k = max(u.more[i].style.y, 1e-3);
            float d2 = glassShapeSDF(p, u.more[i].rect, u.more[i].radii, u.more[i].style.x);
            float h = saturate(0.5 + 0.5 * (d2 - d) / k);
            d = mix(d2, d, h) - k * h * (1.0 - h);
        }
        return d;
    }
    // Premultiplied tint at p: earlier shapes lie on top and colour the glass up to 5 pt around them, with a crisp edge.
    static float4 glassTint(float2 p, constant GlassU& u) {
        int n = int(u.group.x);
        if (n == 0) return u.tint;
        float ds[8];
        ds[0] = glassShapeSDF(p, u.rect, u.radii, u.shape.z);
        float best = ds[0];
        float4 c = u.tint;                                                        // the nearest shape's
        for (int i = 0; i < n; i++) {
            ds[i + 1] = glassShapeSDF(p, u.more[i].rect, u.more[i].radii, u.more[i].style.x);
            if (ds[i + 1] < best) { best = ds[i + 1]; c = u.more[i].tint; }
        }
        float near = 3.0 * u.viewport.w, far = 7.0 * u.viewport.w;
        for (int i = n; i >= 0; i--) c = mix(i == 0 ? u.tint : u.more[i - 1].tint, c, smoothstep(near, far, ds[i]));
        return c;
    }

    // GlassSpec.Fade number n, in the place of the further shapes: the line (px), its kind, sixteen strengths along it.
    static float glassFade(float2 p, constant GlassU& u, int n) {
        constant float4* f = &u.more[0].rect + 6 * n;
        float2 along = f[0].zw - f[0].xy;
        float t = f[1].x > 0.5 ? length(p - f[0].xy) / max(f[0].z, 1e-3) : dot(p - f[0].xy, along) / max(dot(along, along), 1e-3);
        t = saturate(t) * 15.0;
        int i = min(int(t), 14);
        return mix(f[2 + (i >> 2)][i & 3], f[2 + ((i + 1) >> 2)][(i + 1) & 3], t - float(i));
    }

    // Brightness curves of iOS 26's two glass materials (UIButton `.glass()` over twenty-two shades, iOS 26.5).
    static float glassCurve(float x, constant float* y) {
        float t = saturate(x) * 5.0;
        int i = min(int(t), 4);
        return mix(y[i], y[i + 1], t - float(i));
    }
    constant float glassDarkCurve[6] = { 0.075, 0.137, 0.298, 0.373, 0.412, 0.440 };
    constant float glassLightCurve[6] = { 0.600, 0.665, 0.745, 0.863, 0.941, 0.992 };

    vertex GlassOut glassVertex(uint vid [[vertex_id]], constant GlassU& u [[buffer(0)]]) {
        float2 c = float2(vid & 1, vid >> 1);
        float2 p = u.box.xy - 2.0 + c * (u.box.zw + 4.0);
        GlassOut o;
        o.position = float4(p.x / u.viewport.x * 2.0 - 1.0, 1.0 - p.y / u.viewport.y * 2.0, 0.0, 1.0);
        o.px = p;
        return o;
    }

    static float4 glassPixel(GlassOut in, constant GlassU& u, texture2d<float> bd) {
        float d = evalGlassSDF(in.px, u);                                     // < 0 inside
        float cov = clamp(0.5 - d, 0.0, 1.0);
        // The shadow falls outside the outline only, so the glass isn't darkened by it.
        float shade = 0.0;
        if (u.group.y > 0.0 && cov < 1.0) {
            float ds = evalGlassSDF(in.px - float2(0.0, u.group.w), u);
            shade = u.group.y * (0.5 - 0.5 * shErf(float2(ds * 0.70710678 / max(u.group.z, 0.01))).x) * (1.0 - cov) * u.shape.w;
        }
        bool mac27 = u.material.x > 1.5 && u.material.x < 2.5;                    // AppKit's glass of macOS 27
        if (mac27 && cov < 1.0 && d < 2.0 * u.viewport.w) {
            // A dark hairline half a point wide just outside, strongest where the outline runs straight up and down.
            float gx = evalGlassSDF(in.px + float2(0.5, 0.0), u) - evalGlassSDF(in.px - float2(0.5, 0.0), u);
            float gy = evalGlassSDF(in.px + float2(0.0, 0.5), u) - evalGlassSDF(in.px - float2(0.0, 0.5), u);
            float across = gx * gx / max(gx * gx + gy * gy, 1e-6), side = across * across * across * across;
            float line = u.viewport.z > 0.5 ? 0.69 * side : mix(0.078, 0.26, side);
            shade = max(shade, line * saturate(0.5 * u.viewport.w + 0.5 - d) * (1.0 - cov) * u.shape.w);
        }
        if (cov <= 0.0) {
            if (shade <= 0.002) discard_fragment();
            return float4(0.0, 0.0, 0.0, shade);
        }
        float pxPerPt = u.viewport.w;
        float bezel = max(u.shape.x, 1.0);
        float rimPx = max(u.unionParams.w, 1.0) * pxPerPt;
        // Outward normal of the outline: central differences of the SDF handle continuous squircles and
        // metaball unions alike. Only the edge uses it; macOS 27's light has faded out 16 pt inside.
        float2 g = float2(0.0, -1.0);
        float glen = 1.0;
        if (-d <= max(max(bezel, rimPx + 1.0), mac27 ? 16.0 * pxPerPt : 0.0)) {
            g = float2(evalGlassSDF(in.px + float2(0.5, 0.0), u) - evalGlassSDF(in.px - float2(0.5, 0.0), u),
                       evalGlassSDF(in.px + float2(0.0, 0.5), u) - evalGlassSDF(in.px - float2(0.0, 0.5), u));
            glen = length(g);
            g = glen > 1e-5 ? g / glen : float2(0.0, -1.0);
        }
        float e = saturate(-d / bezel);                 // 0 at the rim → 1 where the lens is flat
        // Convex cylindrical lens profile: steep at the tangent rim, flat (distortion-free) in the centre.
        float w = 1.0 - sqrt(saturate(e * (2.0 - e)));
        // Where two shapes meet, their slopes cancel out: the glass is flat there, without a seam.
        if (u.group.x > 0.5) w *= saturate(glen);
        bool dark = u.viewport.z > 0.5;
        float contentScale = u.unionParams.z;
        bool lens = contentScale > 0.0;
        float band = 1.0 - smoothstep(0.0, rimPx, -d);
        float3 col;
        if (u.look.w > 0.5) {
            constexpr sampler s(filter::linear, address::clamp_to_edge);
            float k = u.look.z;
            float2 base, bent = float2(0.0);
            if (lens) {
                // iOS 26 control lens: a flat, sharp interior showing the content at `contentScale`, and a round
                // edge (the bezel) that bends what lies behind it toward the middle, more the closer to the rim and
                // blue more than red: letters and lines crossing it flare out into a rainbow.
                float2 center = u.rect.xy + u.rect.zw * 0.5;
                // The long axis shrinks less than the short one (measured: 0.76 high, 0.9 long).
                float along = 1.0 - (1.0 - contentScale) * 0.4;
                float2 inside = center + (in.px - center) / (u.rect.z >= u.rect.w ? float2(along, contentScale)
                                                                                 : float2(contentScale, along));
                base = inside;
                bent = g * u.shape.y * w;
                if (contentScale < 0.99) {
                    // Measured on the switch: the long sides bend, the round ends hardly, and the colours part the other
                    // way round at the top right and bottom left.
                    float side = u.rect.z >= u.rect.w ? abs(g.y) : abs(g.x);
                    bent *= smoothstep(0.0, 0.85, side);
                    k *= 1.0 + 4.0 * min(g.x * g.y, 0.0);
                }
            } else {
                // Convex platter: the rim magnifies, sampling toward the centre.
                float disp = u.shape.y * w;
                base = in.px;
                bent = g * disp;
            }
            float2 inv = 1.0 / u.region.zw;
            if (lens && w > 0.01) {
                // A spectrum of samples rather than one per channel: the colours run into each other.
                col = float3(0.0);
                float3 sum = float3(0.0);
                for (int i = 0; i < 9; i++) {
                    float t = float(i) / 4.0 - 1.0;                               // -1 red ... 0 green ... 1 blue
                    float3 tone = saturate(1.0 - abs(float3(t + 0.75, t, t - 0.75)) * 1.6);
                    col += tone * bd.sample(s, (base - bent * (1.0 + k * t) - u.region.xy) * inv).rgb;
                    sum += tone;
                }
                col /= sum;
            } else if (all(bent == 0.0)) {
                col = bd.sample(s, (base - u.region.xy) * inv).rgb;
            } else {
                col.r = bd.sample(s, (base - bent * (1.0 + k) - u.region.xy) * inv).r;
                col.g = bd.sample(s, (base - bent - u.region.xy) * inv).g;
                col.b = bd.sample(s, (base - bent * (1.0 - k) - u.region.xy) * inv).b;
            }
        } else {
            col = dark ? float3(0.16, 0.16, 0.17) : float3(0.95, 0.95, 0.96);   // frosted fallback
        }
        col *= 1.0 + u.material.y;                                              // a bar button's lift
        if (dark) col = min(col, float3(1.15));                                 // clamp highlight blowout
        float luma = dot(col, float3(0.2126, 0.7152, 0.0722));
        if (u.material.x >= 10.0) {
            // A material: its colour is in the backdrop already.
            if (u.look.w < 0.5) col = materialColor(col, int(u.material.x) - 10);
        } else if (mac27) {
            // Over white, three grays, black and orange (Tools/MacNative/LiveGlass.swift): dark glass lifts the middle tones, both bring the colour out.
            float3 chroma = col - luma;
            luma = min(luma, 1.0);
            col = dark ? luma * (1.667 - 0.667 * luma) + 1.78 * chroma : luma + 1.9 * chroma;
        } else if (u.material.x >= 0.0 && u.look.w > 0.5) {
            float3 chroma = col - luma;
            col = mix(saturate(glassCurve(luma, glassDarkCurve) + 0.62 * chroma),
                      saturate(glassCurve(luma, glassLightCurve) + 0.39 * chroma), u.material.x);
        } else {
            col = mix(float3(luma), col, u.look.x);
        }
        float4 tint = glassTint(in.px, u);
        float3 untinted = col;
        col = col * (1.0 - tint.a) + tint.rgb;                                  // premultiplied tint veil
        float facing = dot(g, normalize(float2(-0.55, -0.83)));
        // Light: darker outer rim (absorption) in light mode. Both: directional rim specular lit from the
        // top-left (weaker from the bottom-right) plus a soft inner glow along the bezel.
        if (lens) {
            // Only the outline lights up; the interior stays clear.
            if (!dark) col *= 1.0 - 0.12 * band;
            // A slider's (content at its own size) is lit from below: brightest along the bottom, fading up the sides,
            // nothing along the top. The taller lenses have it all round.
            float up = contentScale > 0.99 ? saturate(0.5 + 0.5 * g.y) : 0.86;
            // Bright where the lens shows something bright, faint over an empty track.
            if (dark && contentScale < 0.99) up *= mix(0.45, 1.0, smoothstep(0.2, 0.36, luma));
            col += u.look.y * band * 1.35 * up * up * saturate(1.0 - luma);
            // The outline picks up what runs through the lens at its height (a slider's filled track): it reaches up over
            // the top and fades sooner below.
            if (u.look.w > 0.5 && u.shape.y > 0.0) {
                constexpr sampler rs(filter::linear, address::clamp_to_edge);
                float midY = u.rect.y + u.rect.w * 0.5;
                float3 through = bd.sample(rs, (float2(in.px.x, midY) - u.region.xy) / u.region.zw).rgb;
                float grey = min(through.r, min(through.g, through.b));
                float away = abs(in.px.y - midY) / max(u.rect.w * 0.5, 1.0);
                // Split like the rest of the edge: bluer above, greener below.
                float3 split = mix(float3(0.4, 0.5, 1.0), float3(0.4, 1.0, 0.7), smoothstep(-0.3, 0.3, g.y));
                col += (through - grey) * split * band * 0.32 * (1.0 - 0.5 * away) * (g.y > 0.0 ? 0.7 : 1.0) * smoothstep(0.1, 0.25, away);
            }
        } else if (mac27) {
            // Light from above and below only: 1 pt of it on the edge, fading out over the next few points. An accent takes it in its own colour.
            col = saturate(col);
            float inside = max(-d, 0.0) / pxPerPt, across = g.y * g.y;
            float k = (0.28 * saturate(1.0 - inside / 1.25) + 0.065 * exp(-inside / 2.5)) * across * across * abs(g.y);
            float hue = max(tint.r, max(tint.g, tint.b)) - min(tint.r, min(tint.g, tint.b));
            col += k * (hue > 0.1 ? mix(tint.rgb, float3(1.0), 0.2) : 1.0 - col);
        } else {
            if (dark) {
                // Measured around a `.glass` button on black (iOS 26.5): a line 1 pt wide that fades linearly inward and
                // stops, with no glow behind it. Alike on all four sides, a little brighter at the top left and bottom
                // right corners, faint at the other two.
                float depth = max(-d, 0.0) / rimPx;
                float line = (1.0 - 0.7 * saturate(depth)) * saturate((1.0 - depth) * rimPx + 0.5);
                #ifdef MC_TV
                line *= 1.0 + 0.45 * facing;       // tvOS 26.5: 57 of 255 along the top, 37 along the bottom
                #endif
                float c = dot(g, float2(-0.70711)), q = 1.0 - c * c;
                col += u.look.y * line * (0.195 + 0.56 * (1.0 - q * q));
                col *= 1.0 + u.material.z * line;
            } else {
                // Clear glass is darker toward its edge; the nearly opaque white of a bar isn't (iOS 26.5).
                col *= 1.0 - 0.09 * w * (1.0 - smoothstep(0.65, 0.8, tint.a));
                col += u.look.y * (band * (0.35 + 0.65 * facing * facing) + 0.04 * w);
                col += (1.0 - saturate(col)) * u.material.z * band;
            }
        }
        // Interactive light: a press lights the whole platter, a little brighter around the finger, with
        // only a hint more on the outline.
        if (u.extra.z > 0.001 && u.extra.x >= 0.0) {
            float diag = max(length(u.rect.zw), 1.0);
            float distNorm = length(in.px - u.extra.xy) / diag;
            // Measured on a held `.glass` button (iOS 26.5, dark): 24 of 255 becomes 113 to 119.
            float lit = u.extra.z * (dark ? 0.74 : 1.0);
            float ambientLift = 0.17 * lit;
            // Off the glass, the finger soon lights it only faintly (its light drops to about half).
            float2 beyond = max(max(u.rect.xy - u.extra.xy, u.extra.xy - u.rect.xy - u.rect.zw), 0.0);
            float onGlass = exp(-length(beyond) / (8.0 * pxPerPt));
            float wideGlow = mix(0.5, 1.0, onGlass) * exp(-distNorm * distNorm * 2.2) * 0.14 * lit;
            float focalSpot = onGlass * exp(-distNorm * distNorm * 14.0) * 0.17 * lit;
            float2 touchDir = normalize(u.extra.xy - in.px + float2(1e-4));
            float rimTouch = (0.30 + 0.70 * saturate(dot(g, -touchDir))) * band * lit;
            col += ambientLift + wideGlow + focalSpot + rimTouch * 0.05;
        }
        // Scroll-edge vertical fade (nav bar: fades out toward its bottom; bottom bar: toward its top).
        if (u.extra.w > 100.5) {
            float2 at = in.px - u.rect.xy;
            cov *= glassFade(at, u, 0);
            if (u.extra.w > 101.5) cov *= glassFade(at, u, 1);
        } else if (abs(u.extra.w) > 0.001) {
            float vy = saturate((in.px.y - u.rect.y) / max(u.rect.w, 1.0));
            // 10 + start: solid up to `start`, then a smoothstep to nothing at the far end.
            if (abs(u.extra.w) >= 10.0) {
                float t = u.extra.w > 0.0 ? vy : 1.0 - vy;
                // The blur outlasts the veil (SwiftUI, iOS 26.5): content just under a bar is already faint and still soft.
                // Over a flat colour this is the same as fading both together.
                float veil = 1.0 - smoothstep(abs(u.extra.w) - 10.0, 1.0, t), soft = min(1.0, veil * 2.5);
                col = mix(untinted, col, veil / max(soft, 1e-4));
                cov *= soft;
            } else
            cov *= u.extra.w > 0.0 ? saturate(1.0 - pow(vy, u.extra.w)) : saturate(pow(vy, -u.extra.w));
        }
        // The fade behind a stuck header: a box blurred by `feather`, whose edge lies 2.2 of those inside the outline.
        if (u.material.w > 0.0) {
            float2 lo = in.px - u.rect.xy - 2.2 * u.material.w, hi = lo - (u.rect.zw - 4.4 * u.material.w);
            float2 at = 0.5 * (shErf(lo * (0.70710678 / u.material.w)) - shErf(hi * (0.70710678 / u.material.w)));
            float p = at.x * at.y, veil = tint.a * p, soft = 0.75 * p * p;       // the content is blurred less than it is veiled
            cov = 1.0 - (1.0 - veil) * (1.0 - soft);
            col = ((1.0 - veil) * soft * untinted + tint.rgb * p) / max(cov, 1e-4);
        }
        float a = cov * u.shape.w;
        return float4(col * a, a + shade * (1.0 - a));
    }

    fragment float4 glassFragment(GlassOut in [[stage_in]], constant GlassU& u [[buffer(0)]],
                                  texture2d<float> bd [[texture(0)]]) {
        float4 c = glassPixel(in, u, bd);
        if (u.aa0.w < 0.5) return c;
        float2 lp = float2(dot(u.aa0.xyz, float3(in.px, 1.0)), dot(u.aa1.xyz, float3(in.px, 1.0)));
        float2 h = u.aaRect.zw * 0.5;
        return c * coverage(sdRoundRect(lp - (u.aaRect.xy + h), h, u.aaRadii, u.aa1.w));       // premultiplied
    }
    """
}
#endif
