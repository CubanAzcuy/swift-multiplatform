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
// Modified for SwiftMultiplatform: Bridge.kt's text with SkParagraph. The paragraph breaks the lines; how high each line is follows
// StaticLayout: whole pixels of the fonts' ascent and descent, and LineHeightStyleSpan.android.kt for a line height.
#include "skia_common.h"
#include <algorithm>
#include <cctype>
#include <cmath>
#include <cstring>
#include <cstdlib>

#include "include/core/SkFontArguments.h"

#include "include/core/SkCanvas.h"
#include "include/core/SkFont.h"
#include "include/core/SkBlurTypes.h"
#include "include/core/SkMaskFilter.h"
#include "include/core/SkFontMetrics.h"
#include "include/core/SkFontMgr.h"
#include "include/core/SkFontStyle.h"
#include "include/core/SkTypeface.h"
#include "include/core/SkShader.h"
#include "include/ports/SkFontMgr_fontconfig.h"
#include "include/ports/SkFontScanner_FreeType.h"
#include "modules/skparagraph/include/FontCollection.h"
#include "modules/skparagraph/include/Paragraph.h"
#include "modules/skparagraph/include/ParagraphBuilder.h"
#include "modules/skparagraph/include/ParagraphPainter.h"
#include "modules/skparagraph/include/ParagraphStyle.h"
#include "modules/skparagraph/include/TextStyle.h"
#include "modules/skparagraph/include/TypefaceFontProvider.h"
#include "modules/skunicode/include/SkUnicode_icu.h"

using namespace skia::textlayout;
using sc::f;

namespace {
struct Fonts {
    sk_sp<SkFontMgr> manager = SkFontMgr_New_FontConfig(nullptr, SkFontScanner_Make_FreeType());
    sk_sp<TypefaceFontProvider> own = sk_make_sp<TypefaceFontProvider>();
    sk_sp<FontCollection> collection = sk_make_sp<FontCollection>();
    sk_sp<SkUnicode> unicode = SkUnicodes::ICU::Make();
    std::map<int32_t, std::string> faces;
    std::string desktop;        // the desktop's interface font; empty when it names none
    Fonts() {
        collection->setAssetFontManager(own);
        collection->setDefaultFontManager(manager);
    }
};
Fonts &fonts() { static Fonts *it = new Fonts(); return *it; }

std::vector<SkString> families(int32_t face) {
    auto named = [](std::initializer_list<const char *> l) { std::vector<SkString> v; for (auto n : l) v.emplace_back(n); return v; };
    if (face == 1) return named({"Noto Sans Mono", "DejaVu Sans Mono", "Liberation Mono", "monospace"});
    if (face == 2) return named({"Noto Serif", "DejaVu Serif", "serif"});
    auto v = named({"Roboto", "Noto Sans", "sans-serif"});
    if (!fonts().desktop.empty()) v.insert(v.begin(), SkString(fonts().desktop.c_str()));
    auto it = fonts().faces.find(face);
    if (it != fonts().faces.end()) v.insert(v.begin(), SkString(it->second.c_str()));
    return v;
}

struct Line { float left, width, top, baseline, bottom; size_t start, end, visible; float skTop, skBottom, skBaseline; };
struct Text {
    std::u16string text;
    float size; int32_t weight; bool italic; int32_t face; std::vector<int32_t> spans; float letterSpacing; int32_t look; float fontScale;
    size_t maxLines; bool ellipsis; float layoutWidth = 0, width = 0; bool cut = false;
    std::unique_ptr<Paragraph> paragraph;
    SkColor color = SK_ColorBLACK; SkBlendMode blend = SkBlendMode::kSrcOver;
    std::vector<Line> lines;
    bool styled = false;      // the paragraph has the paint of a brush or stroke
    std::vector<int32_t> extra;      // Bridge.kt's Extra: a header of 11 words, then records (kind, start, end, values)
    bool rtl = false;                // the paragraph's direction
    bool placed = false;             // the spans' gradients know how large the text became
};
std::map<int32_t, Text> texts;
// The fonts and paragraphs of Skia aren't safe on two threads, and the player draws texts while others are measured.
std::mutex lock;
int32_t next = 1;

// Calls `each` with the kind, start, end and values of every record. An end of -1 is the base style.
template <class Each> void records(const std::vector<int32_t> &x, Each each) {
    for (size_t o = 11; o + 3 <= x.size();) {
        int32_t kind = x[o];
        size_t n = kind == 1 || kind == 10 ? 2 : kind == 2 || kind == 6 ? 1 : kind == 3 ? 4 : kind == 7 ? 5
                   : o + 3 < x.size() ? 1 + (size_t)std::max(x[o + 3], 0) : 0;
        if (n == 0 || o + 3 + n > x.size()) break;
        each(kind, x[o + 1], x[o + 2], &x[o + 3]);
        o += 3 + n;
    }
}

// An inline content's place: its units of the text and its size, in pixels or ems of the text there.
struct Spot { size_t start, end; float width, height; bool widthEm, heightEm; int32_t align; };
std::vector<Spot> spots(const Text &t) {
    std::vector<Spot> out;
    records(t.extra, [&](int32_t kind, int32_t start, int32_t end, const int32_t *v) {
        if (kind == 7 && start >= 0 && start < end && (size_t)end <= t.text.size())
            out.push_back({(size_t)start, (size_t)end, f(v[0]), f(v[2]), v[1] != 0, v[3] != 0, v[4]});
    });
    return out;
}

// The first strong letter's direction: 1 right to left, 0 left to right, -1 when there is none.
int strong(const std::u16string &text) {
    for (char16_t c : text) {
        if (c == 0x200F || (c >= 0x0590 && c <= 0x08FF) || (c >= 0xFB1D && c <= 0xFDFF) || (c >= 0xFE70 && c <= 0xFEFC)) return 1;
        if (c == 0x200E || (c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z') || (c >= 0x00C0 && c < 0x0590)
            || (c >= 0x0900 && c < 0x2000) || (c >= 0x2C00 && c < 0x2E00) || (c >= 0x3040 && c < 0xD800)) return 0;
    }
    return -1;
}

// TextDirection from the header: 0 left to right, 1 right to left, 2 first strong or left to right, 3 first strong or right to left.
bool rightToLeft(const Text &t) {
    int how = t.extra.size() > 1 ? t.extra[1] : 2;
    if (how < 2) return how == 1;
    int first = strong(t.text);
    return first < 0 ? how == 3 : first == 1;
}

// `font-feature-settings` as CSS writes it: "smcp, \"ss01\" 1".
void addFeatures(TextStyle &out, const int32_t *v) {
    std::string all;
    for (int32_t i = 0; i < v[0]; i++) if (v[1 + i] > 0 && v[1 + i] < 128) all.push_back((char)v[1 + i]);
    for (size_t at = 0; at < all.size();) {
        size_t comma = std::min(all.find(',', at), all.size());
        std::string one;
        for (size_t i = at; i < comma; i++) if (all[i] != '"' && all[i] != '\'') one.push_back(all[i]);
        at = comma + 1;
        size_t a = one.find_first_not_of(' ');
        if (a == std::string::npos || a + 4 > one.size()) continue;
        std::string value = one.substr(a + 4);
        size_t b = value.find_first_not_of(' ');
        int n = b == std::string::npos || value.compare(b, 2, "on") == 0 ? 1 : value.compare(b, 3, "off") == 0 ? 0 : std::atoi(value.c_str() + b);
        out.addFontFeature(SkString(one.substr(a, 4).c_str()), n);
    }
}

std::unique_ptr<Paragraph> build(const Text &t, const SkPaint *look = nullptr) {
    int align = t.look >> 8 & 7;
    bool rtl = rightToLeft(t);
    auto style = [&](size_t a) {
        float size = t.size; int weight = t.weight; bool italic = t.italic; int face = t.face;
        SkColor color = t.color; bool background = false; SkColor back = 0;
        bool under = t.look & 32, strike = t.look & 64;
        for (size_t o = 0; o + 9 <= t.spans.size(); o += 9) {
            const int32_t *s = &t.spans[o];
            if (a < (size_t)s[0] || a >= (size_t)s[1]) continue;
            int has = s[2];
            if (has & 1) color = (SkColor)s[3];
            if (has & 2) { background = true; back = (SkColor)s[4]; }
            if (has & 4) size = std::round(f(s[5]) * t.fontScale);
            if (has & 8) { weight = s[6]; italic = s[7] != 0; face = s[8]; }
            if (has & 16) under = true;
            if (has & 32) strike = true;
        }
        auto covers = [&](int32_t start, int32_t end) { return end < 0 || (a >= (size_t)start && a < (size_t)end); };
        records(t.extra, [&](int32_t kind, int32_t start, int32_t end, const int32_t *v) {
            if (kind == 6 && covers(start, end)) size *= f(v[0]);      // em: of the size it stands in
        });
        TextStyle out;
        out.setFontSize(size);
        out.setFontFamilies(families(face));
        out.setFontStyle(SkFontStyle(weight, SkFontStyle::kNormal_Width, italic ? SkFontStyle::kItalic_Slant : SkFontStyle::kUpright_Slant));
        SkPaint fg; if (look) fg = *look;
        fg.setAntiAlias(true); fg.setColor(color); fg.setBlendMode(t.blend);     // under a shader only the colour's alpha counts
        out.setForegroundColor(fg);
        if (background) { SkPaint bg; bg.setColor(back); out.setBackgroundColor(bg); }
        if (t.letterSpacing != 0) out.setLetterSpacing((t.look & 16) ? t.letterSpacing * size : t.letterSpacing);
        if (under || strike) {
            out.setDecoration((TextDecoration)((under ? TextDecoration::kUnderline : 0) | (strike ? TextDecoration::kLineThrough : 0)));
            out.setDecorationColor(color);
        }
        // The base style's records come first: a span's override them, and baseline shifts add up.
        float shift = 0, ascent = 0;
        records(t.extra, [&](int32_t kind, int32_t start, int32_t end, const int32_t *v) {
            if (!covers(start, end)) return;
            if (kind == 1) out.setLetterSpacing(v[0] ? f(v[1]) * size : f(v[1]));
            else if (kind == 2) {
                if (ascent == 0) {
                    auto found = fonts().collection->findTypefaces(families(face), out.getFontStyle());
                    if (!found.empty()) { SkFontMetrics m; SkFont(found[0], size).getMetrics(&m); ascent = m.fAscent; }
                }
                shift += std::ceil(ascent * f(v[0]));
            } else if (kind == 3) {
                float r = f(v[3]);
                out.resetShadows();
                out.addShadow(TextShadow((SkColor)v[0], SkPoint::Make(f(v[1]), f(v[2])), r > 0 ? 0.57735f * r + 0.5f : 0));
            } else if (kind == 4) { out.resetFontFeatures(); addFeatures(out, v); }
            else if (kind == 8 || kind == 11) {      // ShaderBrushSpan: under a shader only the colour's alpha counts
                float alpha = f(kind == 8 ? v[3] : v[2]);
                sk_sp<SkShader> shader;
                if (kind == 11) shader = sc::madeShader(v[1]);
                else {      // the same words as a command 20, but in another order
                    std::vector<int32_t> w = {20, v[1] | (v[0] > 8 + 2 * v[8] ? 16 : 0), v[2], v[8], v[4], v[5], v[6], v[7]};
                    if (v[1] == 3) w[4] = v[9], w[5] = v[4], w[6] = v[5], w[7] = v[6];
                    else w.insert(w.end(), v + 9, v + 1 + v[0]);
                    if (v[1] != 3) {     // a place without an end is the text's own (ShaderBrushSpan.setSize)
                        float wide = t.width, high = t.lines.empty() ? 0 : t.lines.back().bottom, at[4] = {f(v[4]), f(v[5]), f(v[6]), f(v[7])};
                        if (wide <= 0 || high <= 0) return;
                        if (at[0] == -INFINITY) at[0] = wide / 2, at[1] = high / 2;
                        if (v[1] != 0 && std::isinf(at[2])) at[2] = std::min(wide, high) / 2;
                        for (int k = 0; k < 4; k++) if (std::isinf(at[k])) at[k] = k % 2 == 0 ? wide : high;
                        std::memcpy(&w[4], at, sizeof(at));
                    }
                    shader = sc::gradientShader(w.data());
                }
                if (!shader) return;
                fg.setShader(std::move(shader));
                if (!std::isnan(alpha)) fg.setAlphaf(std::clamp(alpha, 0.0f, 1.0f));
                out.setForegroundColor(fg);
            } else if (kind == 9) {     // DrawStyleSpan
                float width = f(v[1]);
                fg.setStyle(width >= 0 ? SkPaint::kStroke_Style : SkPaint::kFill_Style);
                fg.setPathEffect(nullptr);
                if (width >= 0) {
                    fg.setStrokeWidth(width);
                    fg.setStrokeCap(v[2] == 1 ? SkPaint::kRound_Cap : v[2] == 2 ? SkPaint::kSquare_Cap : SkPaint::kButt_Cap);
                    fg.setStrokeJoin(v[3] == 1 ? SkPaint::kRound_Join : v[3] == 2 ? SkPaint::kBevel_Join : SkPaint::kMiter_Join);
                    fg.setStrokeMiter(f(v[4]));
                    size_t at = 5;
                    if (v[0] > 4) fg.setPathEffect(sc::readPathEffect(v, at));
                }
                out.setForegroundColor(fg);
            } else if (kind == 5) {
                std::string tag;
                for (int32_t i = 0; i < v[0] && v[1 + i] != ','; i++) tag.push_back((char)v[1 + i]);
                out.setLocale(SkString(tag.c_str()));
            }
        });
        if (shift != 0) out.setBaselineShift(shift);
        return out;
    };
    ParagraphStyle p;
    p.setTextStyle(style(t.text.size()));
    p.setTextDirection(rtl ? TextDirection::kRtl : TextDirection::kLtr);
    p.setTextAlign(align == 2 ? TextAlign::kLeft : align == 3 ? TextAlign::kRight : align == 4 ? TextAlign::kCenter
                   : align == 5 ? TextAlign::kJustify : align == 6 ? TextAlign::kEnd : TextAlign::kStart);
    p.setMaxLines(t.maxLines);
    if (t.ellipsis && t.maxLines != SIZE_MAX) p.setEllipsis(std::u16string(u"\u2026"));
    p.turnHintingOff();
    auto builder = ParagraphBuilder::make(p, fonts().collection, fonts().unicode);
    std::vector<size_t> cuts{0, t.text.size()};
    for (size_t o = 0; o + 9 <= t.spans.size(); o += 9)
        for (int k = 0; k < 2; k++) cuts.push_back(std::min<size_t>(std::max(t.spans[o + k], 0), t.text.size()));
    records(t.extra, [&](int32_t, int32_t start, int32_t end, const int32_t *) {
        if (end < 0) return;
        cuts.push_back(std::min<size_t>(std::max(start, 0), t.text.size()));
        cuts.push_back(std::min<size_t>(end, t.text.size()));
    });
    std::sort(cuts.begin(), cuts.end());
    // SkParagraph counts a placeholder as one unit. The rest of its alternate text stays as word joiners, which take no room,
    // so that every offset stays the string's.
    auto places = spots(t);
    std::u16string shown = t.text;
    for (auto &s : places) for (size_t i = s.start + 1; i < s.end; i++) shown[i] = u'\u2060';
    for (size_t k = 0; k + 1 < cuts.size(); k++) {
        if (cuts[k] == cuts[k + 1]) continue;
        TextStyle here = style(cuts[k]);
        builder->pushStyle(here);
        size_t from = cuts[k];
        for (auto &s : places) if (s.start == from) {
            float em = here.getFontSize();
            static const PlaceholderAlignment how[] = {PlaceholderAlignment::kAboveBaseline, PlaceholderAlignment::kTop, PlaceholderAlignment::kBottom,
                                                       PlaceholderAlignment::kMiddle, PlaceholderAlignment::kTop, PlaceholderAlignment::kBottom, PlaceholderAlignment::kMiddle};
            builder->addPlaceholder(PlaceholderStyle(s.widthEm ? s.width * em : s.width, s.heightEm ? s.height * em : s.height,
                                                     how[std::min(std::max(s.align, 0), 6)], TextBaseline::kAlphabetic, 0));
            from++;
            break;
        }
        builder->addText(shown.substr(from, cuts[k + 1] - from));
        builder->pop();
    }
    return builder->Build();
}

// The rectangles of [a, b) as the paragraph has them.
std::vector<TextBox> boxes(const Text &t, size_t a, size_t b) {
    if (a >= b) return {};
    return t.paragraph->getRectsForRange((unsigned)a, (unsigned)b, RectHeightStyle::kTight, RectWidthStyle::kTight);
}

size_t lineOf(const Text &t, size_t offset) {
    size_t i = 0;
    while (i + 1 < t.lines.size() && t.lines[i + 1].start <= offset) i++;
    return i;
}

// Where the caret before `offset` stands.
float horizontal(const Text &t, size_t offset) {
    if (t.lines.empty()) return 0;
    const Line &l = t.lines[lineOf(t, offset)];
    offset = std::min(offset, t.text.size());
    if (offset < l.visible) {
        for (size_t end = offset + 1; end <= std::min(offset + 4, l.visible); end++) {
            auto r = boxes(t, offset, end);
            if (!r.empty()) return r.front().direction == TextDirection::kLtr ? r.front().rect.left() : r.front().rect.right();
        }
    }
    for (size_t start = offset; start > l.start && start + 4 > offset;) {
        auto r = boxes(t, --start, offset);
        if (!r.empty()) return r.back().direction == TextDirection::kLtr ? r.back().rect.right() : r.back().rect.left();
    }
    return l.left;
}

// StaticLayout's lines from the paragraph's: see the top of the file.
void arrange(Text &t, float lineHeight) {
    std::vector<LineMetrics> metrics;
    if (!t.text.empty()) t.paragraph->getLineMetrics(metrics);
    // The fonts of an empty line are those of a space in the paragraph's style.
    float emptyAscent = 0, emptyDescent = 0;
    if (metrics.empty() || t.text.back() == u'\n') {
        Text space{u" ", t.size, t.weight, t.italic, t.face, {}, 0, 0, 1, SIZE_MAX, false};
        auto p = build(space); p->layout(10000);
        std::vector<LineMetrics> m; p->getLineMetrics(m);
        if (!m.empty()) { emptyAscent = m[0].fAscent; emptyDescent = m[0].fDescent; }
    }
    struct Raw { float ascent, descent, left, width, skTop, skBottom; size_t start, end, visible; float skBaseline; };
    std::vector<Raw> raw;
    for (auto &m : metrics)
        raw.push_back({(float)m.fAscent, (float)m.fDescent, (float)m.fLeft, (float)m.fWidth, (float)(m.fBaseline - m.fAscent), (float)(m.fBaseline + m.fDescent),
                       m.fStartIndex, std::min(m.fEndIncludingNewline, t.text.size()), std::min(m.fEndExcludingWhitespaces, t.text.size()), (float)m.fBaseline});
    // For a newline at the end SkParagraph has a line of its own that claims to hold that newline; Android's is empty and after it.
    size_t n = t.text.size();
    if (raw.size() >= 2 && t.text.back() == u'\n' && raw.back().start == n - 1 && raw[raw.size() - 2].end == n) raw.pop_back();
    bool wantsEmpty = raw.empty() || (t.text.back() == u'\n' && raw.back().start < t.text.size() && raw.size() < t.maxLines);
    if (wantsEmpty) {
        float top = raw.empty() ? 0 : raw.back().skBottom;
        // It stands where the alignment puts a line of no width.
        int align = t.look >> 8 & 7;
        bool rtl = rightToLeft(t);
        float left = align == 4 ? t.layoutWidth / 2 : align == 2 ? 0 : align == 3 || (align == 6) != rtl ? t.layoutWidth : 0;
        raw.push_back({emptyAscent, emptyDescent, left, 0, top, top + emptyAscent + emptyDescent, t.text.size(), t.text.size(), t.text.size(), top + emptyAscent});
    }
    // calculateTargetMetrics, from the first line's fonts.
    int target = (int)std::ceil(lineHeight), ascent = 0, descent = 0, firstAscent = 0, lastDescent = 0, topPadding = 0, bottomPadding = 0;
    bool trimFirst = t.look & 1, trimLast = t.look & 2;
    // LineHeightStyle.Mode: 0 fixed, 1 minimum, 2 tight, 3 per line.
    int mode = t.extra.size() > 9 ? t.extra[9] : 0;
    int given = t.look >> 12 & 0x3fff;      // LineHeightStyle's topRatio in ten thousandths and one; 0: in proportion
    float topRatio = given == 0 ? -1 : (given - 1) / 10000.0f;
    // A text that is surely one line takes its line height from the paragraph (AndroidParagraph.calculateLineHeight).
    if (lineHeight > 0 && (t.look & 128) && raw.size() == 1) {
        const Raw &r = raw[0];
        int a = -(int)std::lround(r.ascent), d = (int)std::lround(r.descent), height = d - a;
        float diff = lineHeight - height, ceiled = std::ceil(diff), offset = 0, resolved = height;
        bool bottom = !t.paragraph->didExceedMaxLines() && trimLast;
        float ratio = topRatio != -1 ? topRatio : height != 0 ? std::abs(a) / (float)height : 0.5f;
        float descentDiff = std::ceil(ceiled * (diff <= 0 ? ratio : 1 - ratio));
        if ((trimFirst && bottom && mode != 2) || (mode == 1 && diff <= 0) || (mode != 2 && diff < 0)) {
        } else if (diff < 0) {      // tight
            offset = trimFirst ? ceiled - descentDiff : 0;
            resolved = height + offset + (!t.paragraph->didExceedMaxLines() && !trimLast ? 0 : descentDiff);
        } else {
            offset = trimFirst ? 0 : ceiled - descentDiff;
            resolved = height + offset + (bottom ? 0 : descentDiff);
        }
        t.lines.push_back({r.left, r.width, 0, offset - a, resolved, r.start, r.end, r.visible, r.skTop, r.skBottom, r.skBaseline});
        return;
    }
    if (lineHeight > 0 && mode != 3) {
        int a = -(int)std::lround(raw[0].ascent), d = (int)std::lround(raw[0].descent), height = d - a;
        if (height > 0) {
            int diff = target - height;
            if (mode == 1 && diff <= 0) { ascent = a; descent = d; firstAscent = a; lastDescent = d; }
            else {
                float ratio = topRatio == -1 ? std::abs((float)a) / height : topRatio;
                int descentDiff = diff <= 0 ? (int)std::ceil(diff * ratio) : (int)std::ceil(diff * (1 - ratio));
                descent = d + descentDiff; ascent = descent - target;
                if (mode == 2 && diff < 0) {
                    firstAscent = trimFirst ? std::max(a, ascent) : std::min(a, ascent);
                    lastDescent = trimLast ? std::min(d, descent) : std::max(d, descent);
                } else {
                    firstAscent = trimFirst ? a : ascent; lastDescent = trimLast ? d : descent;
                    topPadding = std::max(0, firstAscent - a); bottomPadding = d > lastDescent ? std::max(topPadding, d - lastDescent) : 0;
                }
            }
        } else lineHeight = 0;
    }
    float top = 0;
    for (size_t i = 0; i < raw.size(); i++) {
        auto &r = raw[i];
        bool first = i == 0, last = i + 1 == raw.size();
        int a = -(int)std::lround(r.ascent), d = (int)std::lround(r.descent);
        if (lineHeight > 0 && mode == 3) {      // per line: each grows from its own fonts, none shrinks
            int height = d - a, diff = target - height;
            if (height > 0 && diff > 0 && !(first && last && trimFirst && trimLast)) {
                float ratio = topRatio == -1 ? std::abs((float)a) / height : topRatio;
                int grown = d + (int)std::ceil(diff * (1 - ratio)), raised = grown - target;
                a = first && trimFirst ? a : std::min(a, raised);
                d = last && trimLast ? d : std::max(d, grown);
            }
        } else if (lineHeight > 0 && !(first && last && trimFirst && trimLast && mode != 2)) { a = first ? firstAscent : ascent; d = last ? lastDescent : descent; }
        float baseline = top - a, bottom = baseline + d;
        float shownTop = first ? top : top + topPadding, shownBaseline = baseline + topPadding;
        float shownBottom = bottom + topPadding + (last ? bottomPadding : 0);
        t.lines.push_back({r.left, r.width, shownTop, shownBaseline, shownBottom, r.start, r.end, r.visible, r.skTop, r.skBottom, r.skBaseline});
        top = bottom;
    }
}
}  // namespace

float sc_font_line_height(float size) {
    std::lock_guard guard(lock);
    auto found = fonts().collection->findTypefaces(families(0), SkFontStyle());
    if (found.empty()) return 0;
    SkFont font(found[0], size);
    font.setHinting(SkFontHinting::kNone);
    SkFontMetrics m;
    font.getMetrics(&m);
    return std::lround(-m.fAscent) + std::lround(m.fDescent);
}

void sc_font_default(const char *family) {
    std::lock_guard<std::mutex> g(lock);
    fonts().desktop = family;
}

bool sc_font_has(const char *family) {
    std::lock_guard<std::mutex> g(lock);
    auto found = fonts().manager->matchFamily(family);
    return found && found->count() > 0;
}

void sc_font_face(int32_t code, const char *spec) {
    std::lock_guard<std::mutex> g(lock);
    Fonts &all = fonts();
    if (all.faces.count(code)) return;
    std::string name(spec);
    size_t tab = name.find('\t');
    std::string settings = tab == std::string::npos ? std::string() : name.substr(tab + 1);      // 'wght' 700, ...
    name = name.substr(0, tab);
    if (!name.empty() && name[0] == '/') {
        std::string alias = "face" + std::to_string(code);
        if (auto face = all.manager->makeFromFile(name.c_str())) {
            std::vector<SkFontArguments::VariationPosition::Coordinate> axes;
            for (size_t p = 0; (p = settings.find('\'', p)) != std::string::npos && p + 6 <= settings.size(); p += 6)
                axes.push_back({SkSetFourByteTag(settings[p + 1], settings[p + 2], settings[p + 3], settings[p + 4]), std::strtof(settings.c_str() + p + 6, nullptr)});
            if (!axes.empty()) {
                SkFontArguments args;
                args.setVariationDesignPosition({axes.data(), (int)axes.size()});
                if (auto varied = face->makeClone(args)) face = varied;
            }
            all.own->registerTypeface(face, SkString(alias.c_str()));
            name = alias;
        }
    }
    all.faces[code] = name;
}

int32_t sc_text_measure(const uint16_t *text, int32_t length, float size, int32_t weight, bool italic, int32_t width, int32_t max_lines, bool ellipsis,
                        int32_t face, const int32_t *spans, int32_t span_count, int32_t min_width, float letter_spacing, float line_height, int32_t look, float font_scale,
                        const int32_t *extra, int32_t extra_count) {
    std::lock_guard<std::mutex> g(lock);
    Text t{std::u16string((const char16_t *)text, length), size, weight, (bool)italic, face, std::vector<int32_t>(spans, spans + span_count * 9),
           letter_spacing, look, font_scale, max_lines < 0 || max_lines == INT32_MAX ? SIZE_MAX : (size_t)max_lines, (bool)ellipsis};
    t.extra.assign(extra, extra + extra_count);
    t.paragraph = build(t);
    int align = look >> 8 & 7;
    int spaced = letter_spacing != 0 && length > 0 ? 1 : 0;
    float desired = 0;
    // Lines that stand at the right are laid out in the width the text will have, or they would be drawn beside it (Bridge.kt's `aligned`).
    t.rtl = rightToLeft(t);
    bool placed = align > 1 || t.rtl;
    if (width < 0 || placed) { t.paragraph->layout(1e7f); desired = std::ceil(t.paragraph->getMaxIntrinsicWidth()); }
    float w;
    if (placed) { w = std::max(desired + spaced, (float)min_width); if (width >= 0) w = std::min(w, (float)width); }
    else w = width >= 0 ? (float)width : desired + spaced;
    t.layoutWidth = w;
    t.paragraph->layout(w);
    arrange(t, line_height);
    // An ellipsis also cuts where the height does: the header's last word, -1 when it doesn't.
    int32_t room = t.extra.size() > 10 ? t.extra[10] : -1;
    if (room >= 0) {
        size_t fit = 0;
        while (fit < t.lines.size() && t.lines[fit].bottom <= room) fit++;
        fit = std::max<size_t>(fit, 1);
        if (fit < t.lines.size()) {
            t.maxLines = fit;
            t.paragraph = build(t);
            t.paragraph->layout(w);
            t.lines.clear();
            arrange(t, line_height);
        }
    }
    // As wide as Compose makes it: text that had to wrap, or was cut, takes the width it was given.
    float widest = 0;
    for (auto &l : t.lines) {
        // Android counts the spaces at the end of a line.
        if (l.end > l.visible) {
            auto r = boxes(t, l.visible, l.end > l.visible && t.text[l.end - 1] == u'\n' ? l.end - 1 : l.end);
            for (auto &b : r) l.width = std::max(l.width, b.rect.right() - l.left);
        }
        widest = std::max(widest, l.width);
    }
    t.cut = t.paragraph->didExceedMaxLines();
    bool wrapped = false;
    for (size_t i = 0; i + 1 < t.lines.size(); i++) { size_t e = t.lines[i].end; if (e > 0 && t.text[e - 1] != u'\n') wrapped = true; }
    if (placed) widest = w;
    else if (width >= 0 && (wrapped || (t.cut && (ellipsis || t.lines.empty() || t.lines.back().end == 0 || t.text[t.lines.back().end - 1] != u'\n')))) widest = w;
    else widest = std::ceil(widest) + spaced;
    if (width >= 0) widest = std::min(widest, (float)width);
    t.width = widest;
    int32_t id = next++;
    texts.emplace(id, std::move(t));
    return id;
}

int32_t sc_text_placeholders(int32_t id, float *out, int32_t capacity) {
    std::lock_guard<std::mutex> g(lock);
    auto it = texts.find(id);
    if (it == texts.end() || it->second.lines.empty()) return 0;
    Text &t = it->second;
    auto places = spots(t);
    int32_t n = (int32_t)places.size();
    for (int32_t i = 0; i < n && i < capacity; i++) {
        const Spot &s = places[i];
        const Line &l = t.lines[lineOf(t, s.start)];
        auto r = s.start < l.end ? boxes(t, s.start, s.start + 1) : std::vector<TextBox>();
        float v[5] = {0, 0, 0, 0, 0};
        if (!r.empty()) {
            SkRect box = r.front().rect;
            float height = box.height();
            // AndroidParagraph's placeholderRects: three go by the line, the others by the baseline and the fonts.
            float top = s.align == 1 ? l.top : s.align == 2 ? l.bottom - height : s.align == 3 ? (l.top + l.bottom - height) / 2
                        : box.top() + l.baseline - l.skBaseline;
            v[0] = 1; v[1] = box.left(); v[2] = top; v[3] = box.right(); v[4] = top + height;
        }
        std::memcpy(out + i * 5, v, sizeof(v));
    }
    return n;
}

int32_t sc_text_lines(int32_t id, float *width, bool *cut, float *lines, int32_t capacity) {
    std::lock_guard<std::mutex> g(lock);
    auto it = texts.find(id);
    if (it == texts.end()) return 0;
    Text &t = it->second;
    *width = t.width; *cut = t.cut;
    int32_t n = (int32_t)t.lines.size();
    for (int32_t i = 0; i < n && i < capacity; i++) {
        const Line &l = t.lines[i];
        // The eighth as Bridge.kt's `keep`: 1 ellipsized, 2 a right-to-left paragraph.
        int flags = (t.cut && t.ellipsis && i + 1 == n ? 1 : 0) | (t.rtl ? 2 : 0);
        float v[8] = {l.left, l.width, l.top, l.baseline, l.bottom, (float)l.start, (float)l.end, (float)flags};
        std::memcpy(lines + i * 8, v, sizeof(v));
    }
    return n;
}

// The punctuation categories of Unicode (not its symbols), in the blocks that text commonly has them.
static bool punctuation(char16_t c) {
    if (c < 128) return c != 0 && std::strchr("!\"#%&'()*,-./:;?@[\\]_{}", (int)c) != nullptr;
    return c == 0x00A1 || c == 0x00A7 || c == 0x00AB || c == 0x00B6 || c == 0x00B7 || c == 0x00BB || c == 0x00BF
        || (c >= 0x2010 && c <= 0x2027) || (c >= 0x2030 && c <= 0x205E) || (c >= 0x3001 && c <= 0x3003) || (c >= 0x3008 && c <= 0x3011)
        || (c >= 0x3014 && c <= 0x301F) || (c >= 0xFF01 && c <= 0xFF0F && c != 0xFF04 && c != 0xFF0B) || c == 0x060C || c == 0x061B || c == 0x061F;
}

float sc_text_query(int32_t id, int32_t what, int32_t a, float x) {
    std::lock_guard<std::mutex> g(lock);
    auto it = texts.find(id);
    if (it == texts.end()) return 0;
    Text &t = it->second;
    size_t at = std::min<size_t>(std::max(a, 0), t.text.size());
    switch (what) {
        case 0: return horizontal(t, at);      // the secondary place (x != 0) is still the primary one
        case 5: {
            // A handle takes the direction of the character before it when asked to.
            if (x != 0 && at > 0) {
                auto r = boxes(t, at - 1, at);
                if (!r.empty()) return r.back().direction == TextDirection::kLtr ? r.back().rect.right() : r.back().rect.left();
            }
            return horizontal(t, at);
        }
        case 1: {
            if (a < 0 || (size_t)a >= t.lines.size()) return 0;
            const Line &l = t.lines[a];
            // Never the end of a line that wraps: that is where the next one starts.
            bool wraps = (size_t)a + 1 < t.lines.size();
            size_t end = l.end > l.start && (wraps || t.text[l.end - 1] == u'\n') ? l.end - 1 : l.end;
            if (end > l.start && end < t.text.size() && t.text[end] >= 0xDC00 && t.text[end] <= 0xDFFF) end--;
            auto p = t.paragraph->getGlyphPositionAtCoordinate(x, (l.skTop + l.skBottom) / 2);
            return (float)std::min(std::max((size_t)std::max(p.position, 0), l.start), end);
        }
        case 4: return t.layoutWidth;
        case 9: return t.paragraph->getMinIntrinsicWidth();
        case 7: case 8: {
            // TextLayoutResult.getBoundingBox: the glyph's own sides, whichever way it runs.
            auto r = boxes(t, at, std::min(at + 1, t.text.size()));
            return r.empty() ? horizontal(t, at) : what == 7 ? r.front().rect.left() : r.front().rect.right();
        }
        case 6: { auto r = boxes(t, at, at + 1); return !r.empty() && r.front().direction == TextDirection::kRtl ? 1 : 0; }
        default: {
            auto word = [&](size_t i) { char16_t c = t.text[i]; return c > 127 ? c != 0x00A0 && !punctuation(c) && !(c >= 0x2000 && c <= 0x206F) : std::isalnum((int)c) != 0; };
            // WordBoundary.android.kt: a run of punctuation is taken as a word of its own.
            size_t i = at;
            if (what == 2) {
                if (at > 0 && word(at - 1)) return (float)t.paragraph->getWordBoundary((unsigned)at - 1).start;
                while (i > 0 && punctuation(t.text[i - 1])) i--;
                return (float)i;
            }
            if (at < t.text.size() && word(at)) return (float)t.paragraph->getWordBoundary((unsigned)at).end;
            while (i < t.text.size() && punctuation(t.text[i])) i++;
            return (float)i;
        }
    }
}

int32_t sc_text_selection(int32_t id, int32_t start, int32_t end, float *out, int32_t capacity) {
    std::lock_guard<std::mutex> g(lock);
    auto it = texts.find(id);
    if (it == texts.end()) return 0;
    Text &t = it->second;
    int32_t n = 0;
    for (size_t i = 0; i < t.lines.size(); i++) {
        const Line &l = t.lines[i];
        size_t a = std::max<size_t>(std::max(start, 0), l.start), b = std::min<size_t>(std::max(end, 0), l.end);
        if (a >= b) continue;
        // Android's selection runs to the edge of the layout where it goes on to another line.
        // One rectangle for each run, so text between two of them in a mixed line stays unmarked.
        auto put = [&](float from, float to) { if (to > from && n < capacity) { out[n * 3] = (float)i; out[n * 3 + 1] = from; out[n * 3 + 2] = to; n++; } };
        size_t shown = b > 0 && t.text[b - 1] == u'\n' ? b - 1 : b;
        auto found = boxes(t, a, shown);
        float left = 1e9f, right = -1e9f;
        for (auto &r : found) { left = std::min(left, r.rect.left()); right = std::max(right, r.rect.right()); put(r.rect.left(), r.rect.right()); }
        if (found.empty()) left = right = horizontal(t, a);
        // On to another line, or from one: to the paragraph's end side, or from its start side.
        bool onward = (size_t)end > l.end || ((size_t)end == l.end && b > shown), from = (size_t)start < l.start;
        if (onward) { if (t.rtl) put(0, left); else put(right, t.layoutWidth); }
        if (from) { if (t.rtl) put(right, t.layoutWidth); else put(0, left); }
    }
    return n;
}

namespace {
// Draws a paragraph with every letter in another colour: its lines keep the paint they were first drawn with.
struct Recolored final : ParagraphPainter {
    SkCanvas *canvas; SkColor color;
    Recolored(SkCanvas *canvas, SkColor color) : canvas(canvas), color(color) {}
    SkPaint paint(const SkPaintOrID &p) { return std::holds_alternative<SkPaint>(p) ? std::get<SkPaint>(p) : SkPaint(); }
    void drawTextBlob(const sk_sp<SkTextBlob> &blob, SkScalar x, SkScalar y, const SkPaintOrID &p) override {
        SkPaint mine = paint(p); mine.setColor(color); canvas->drawTextBlob(blob, x, y, mine);
    }
    void drawTextShadow(const sk_sp<SkTextBlob> &blob, SkScalar x, SkScalar y, SkColor shadow, SkScalar sigma) override {
        SkPaint p; p.setColor(shadow);
        if (sigma > 0) p.setMaskFilter(SkMaskFilter::MakeBlur(kNormal_SkBlurStyle, sigma, false));
        canvas->drawTextBlob(blob, x, y, p);
    }
    void drawRect(const SkRect &r, const SkPaintOrID &p) override { canvas->drawRect(r, paint(p)); }
    void drawFilledRect(const SkRect &r, const DecorationStyle &d) override { SkPaint p = d.skPaint(); p.setStroke(false); canvas->drawRect(r, p); }
    void drawPath(const SkPath &path, const DecorationStyle &d) override { canvas->drawPath(path, d.skPaint()); }
    void drawLine(SkScalar x0, SkScalar y0, SkScalar x1, SkScalar y1, const DecorationStyle &d) override { canvas->drawLine(x0, y0, x1, y1, d.skPaint()); }
    void clipRect(const SkRect &r) override { canvas->clipRect(r); }
    void translate(SkScalar dx, SkScalar dy) override { canvas->translate(dx, dy); }
    void save() override { canvas->save(); }
    void restore() override { canvas->restore(); }
};
}

namespace sc {
void freeText(int32_t id) { std::lock_guard<std::mutex> g(lock); texts.erase(id); }

void paintText(SkCanvas *canvas, int32_t id, float x, float y, SkColor color, SkBlendMode blend, const SkPaint *look) {
    std::lock_guard<std::mutex> g(lock);
    auto it = texts.find(id);
    if (it == texts.end()) return;
    Text &t = it->second;
    // SkParagraph draws its underlines and line-throughs without the text's shader: such a text is drawn in one colour
    // into a layer that the shader then fills.
    bool masked = false;
    if (look && look->getShader()) {
        masked = (t.look & (32 | 64)) != 0;
        for (size_t o = 0; o + 9 <= t.spans.size(); o += 9) if (t.spans[o + 2] & (16 | 32)) masked = true;
    }
    SkAutoCanvasRestore restore(canvas, true);
    SkPaint plain;
    const SkPaint *with = look;
    SkBlendMode textBlend = blend;
    if (masked) {
        SkPaint layer; layer.setBlendMode(blend);
        canvas->saveLayer(nullptr, &layer);
        plain = *look; plain.setShader(nullptr); with = &plain; textBlend = SkBlendMode::kSrcOver;
    }
    if (look) { canvas->translate(x, y); x = 0; y = 0; }      // the shader's places count from the text's corner
    // The places of a span's shader count from the text's corner too, and an app's own shader may have other uniforms now.
    bool shaded = false, live = false;
    records(t.extra, [&](int32_t kind, int32_t, int32_t, const int32_t *) { if (kind == 8 || kind == 11) shaded = true; if (kind == 11) live = true; });
    if (shaded) { canvas->translate(x, y); x = 0; y = 0; }
    if (shaded && !t.placed) { t.placed = true; live = true; }
    bool recolored = false;
    if (!live && !look && !t.styled && t.color != color && t.blend == textBlend && t.spans.empty() && (t.look & (32 | 64)) == 0) {
        // Only the colour is another, and it is every letter's: the lines stay as they are.
        recolored = true;
    } else if (live || look || t.styled || t.color != color || t.blend != textBlend) {
        t.color = color; t.blend = textBlend; t.styled = look != nullptr;
        t.paragraph = build(t, with);
        t.paragraph->layout(t.layoutWidth);
    }
    // All lines at once when they stand where the paragraph has them, else line by line.
    float shift = t.lines.empty() ? 0 : t.lines[0].top - t.lines[0].skTop;
    bool together = true;
    std::vector<float> down;
    std::vector<LineMetrics> m; t.paragraph->getLineMetrics(m);
    for (size_t i = 0; i < t.lines.size(); i++) {
        down.push_back(i < m.size() ? std::round(t.lines[i].baseline - (float)m[i].fBaseline) : shift);
        if (down[i] != down[0]) together = false;
    }
    Recolored other(canvas, color);
    auto draw = [&](float x, float y) { if (recolored) t.paragraph->paint(&other, x, y); else t.paragraph->paint(canvas, x, y); };
    if (together) draw(x, y + (down.empty() ? 0 : down[0]));
    else for (size_t i = 0; i < m.size() && i < t.lines.size(); i++) {
        const Line &l = t.lines[i];
        canvas->save();
        canvas->translate(x, y + down[i]);
        float above = i == 0 ? 1000 : 0, below = i + 1 == t.lines.size() ? 1000 : 0;
        canvas->clipRect(SkRect::MakeLTRB(-1000, l.skTop - above, t.layoutWidth + 1000, l.skBottom + below));
        draw(0, 0);
        canvas->restore();
    }
    if (masked) {
        SkPaint fill; fill.setShader(look->refShader()); fill.setBlendMode(SkBlendMode::kSrcIn);
        canvas->drawPaint(fill);
    }
}
}
