// SPDX-License-Identifier: Apache-2.0
// The Linux window: SDL3 for the window and its events, Skia's Ganesh on OpenGL ES for the pixels, and Skia in memory when
// there is no GPU. See include/ComposeWindow.h.
#include "skia_common.h"

#if COMPOSE_SDL
#include <SDL3/SDL.h>
#include <poll.h>
#include <unistd.h>
#include <atomic>
#include <ctime>
#include <thread>

#include "include/core/SkStream.h"
#include "include/core/SkSurface.h"
#include "include/encode/SkPngEncoder.h"
#include "include/codec/SkCodec.h"
#include "include/codec/SkPngDecoder.h"
#include "include/gpu/GpuTypes.h"
#include "include/gpu/ganesh/GrBackendSurface.h"
#include "include/gpu/ganesh/GrDirectContext.h"
#include "include/gpu/ganesh/SkSurfaceGanesh.h"
#include "include/gpu/ganesh/gl/GrGLAssembleInterface.h"
#include "include/gpu/ganesh/gl/GrGLBackendSurface.h"
#include "include/gpu/ganesh/gl/GrGLDirectContext.h"
#include "include/gpu/ganesh/gl/GrGLInterface.h"

struct cw_window {
    SDL_Window *window = nullptr;
    SDL_GLContext gl = nullptr;
    sk_sp<GrDirectContext> context;
    sk_sp<SkSurface> surface;       // wraps the window's framebuffer, or is memory without a GPU
    int width = 0, height = 0;      // of the surface
    std::string text;
    bool vsync = false;
};

namespace {
Uint32 wakeEvent = 0;
SDL_Semaphore *drained = nullptr;
SDL_Cursor *cursors[4] = {};

// File dialogs that have not answered. SDL reads the portal's answer only when it pumps events, and an idle wait pumps every
// few seconds, so the wait is short while one is open.
std::atomic<int> choosing{0};

struct Choice {
    std::vector<std::string> names, patterns;
    std::vector<SDL_DialogFileFilter> filters;      // point into the two above; SDL wants them until it answers
    std::string location;
    cw_files_done done;
    void *user;
};

void SDLCALL chosen(void *data, const char *const *files, int) {
    auto choice = static_cast<Choice *>(data);
    int32_t count = -1;
    if (files) for (count = 0; files[count]; count++) {}
    else SDL_Log("File dialog: %s", SDL_GetError());
    choice->done(choice->user, files, count);
    delete choice;
    choosing--;
}

int64_t monotonicMs() { timespec t; clock_gettime(CLOCK_MONOTONIC, &t); return t.tv_sec * 1000LL + t.tv_nsec / 1000000; }

bool makeGpu(cw_window &w) {
    w.gl = SDL_GL_CreateContext(w.window);
    if (!w.gl) return false;
    auto interface = GrGLMakeAssembledGLESInterface(nullptr, [](void *, const char *name) -> GrGLFuncPtr { return (GrGLFuncPtr)SDL_GL_GetProcAddress(name); });
    w.context = interface ? GrDirectContexts::MakeGL(interface) : nullptr;
    if (!w.context) { SDL_GL_DestroyContext(w.gl); w.gl = nullptr; return false; }
    w.vsync = SDL_GL_SetSwapInterval(1);
    return true;
}

void makeSurface(cw_window &w, int width, int height) {
    if (w.surface && w.width == width && w.height == height) return;
    w.surface = nullptr;
    w.width = width; w.height = height;
    if (w.context) {
        GrGLFramebufferInfo framebuffer{0, 0x8058 /* GL_RGBA8 */};
        auto target = GrBackendRenderTargets::MakeGL(width, height, 0, 8, framebuffer);
        w.surface = SkSurfaces::WrapBackendRenderTarget(w.context.get(), target, kBottomLeft_GrSurfaceOrigin, kRGBA_8888_SkColorType, nullptr, nullptr);
    } else {
        w.surface = SkSurfaces::Raster(SkImageInfo::Make(width, height, kBGRA_8888_SkColorType, kPremul_SkAlphaType));
    }
}

int32_t androidKey(SDL_Keycode k) {
    if (k >= SDLK_A && k <= SDLK_Z) return 29 + int(k - SDLK_A);
    if (k >= SDLK_0 && k <= SDLK_9) return 7 + int(k - SDLK_0);
    if (k >= SDLK_F1 && k <= SDLK_F12) return 131 + int(k - SDLK_F1);
    switch (k) {
        case SDLK_UP: return 19;
        case SDLK_DOWN: return 20;
        case SDLK_LEFT: return 21;
        case SDLK_RIGHT: return 22;
        case SDLK_TAB: case SDLK_LEFT_TAB: return 61;
        case SDLK_SPACE: return 62;
        case SDLK_RETURN: return 66;
        case SDLK_KP_ENTER: return 160;
        case SDLK_BACKSPACE: return 67;
        case SDLK_MINUS: return 69;
        case SDLK_EQUALS: return 70;
        case SDLK_COMMA: return 55;
        case SDLK_PERIOD: return 56;
        case SDLK_SLASH: return 76;
        case SDLK_APPLICATION: case SDLK_MENU: return 82;
        case SDLK_PAGEUP: return 92;
        case SDLK_PAGEDOWN: return 93;
        case SDLK_ESCAPE: return 111;
        case SDLK_DELETE: return 112;
        case SDLK_HOME: return 122;
        case SDLK_END: return 123;
        case SDLK_INSERT: return 124;
        case SDLK_AC_BACK: return 4;
        case SDLK_LSHIFT: return 59;
        case SDLK_RSHIFT: return 60;
        case SDLK_LCTRL: return 113;
        case SDLK_RCTRL: return 114;
        case SDLK_LALT: return 57;
        case SDLK_RALT: return 58;
        case SDLK_LGUI: return 117;
        case SDLK_RGUI: return 118;
        case SDLK_CAPSLOCK: return 115;
        case SDLK_KP_0: return 144;
        case SDLK_KP_1: return 145;
        case SDLK_KP_2: return 146;
        case SDLK_KP_3: return 147;
        case SDLK_KP_4: return 148;
        case SDLK_KP_5: return 149;
        case SDLK_KP_6: return 150;
        case SDLK_KP_7: return 151;
        case SDLK_KP_8: return 152;
        case SDLK_KP_9: return 153;
        case SDLK_KP_DIVIDE: return 154;
        case SDLK_KP_MULTIPLY: return 155;
        case SDLK_KP_MINUS: return 156;
        case SDLK_KP_PLUS: return 157;
        case SDLK_KP_PERIOD: return 158;
        case SDLK_GRAVE: return 68;
        case SDLK_LEFTBRACKET: return 71;
        case SDLK_RIGHTBRACKET: return 72;
        case SDLK_BACKSLASH: return 73;
        case SDLK_SEMICOLON: return 74;
        case SDLK_APOSTROPHE: return 75;
        default: return 0;
    }
}
int32_t meta(SDL_Keymod m) {
    return (m & SDL_KMOD_SHIFT ? CW_SHIFT : 0) | (m & SDL_KMOD_LALT ? CW_ALT : 0) | (m & SDL_KMOD_CTRL ? CW_CTRL : 0) | (m & SDL_KMOD_GUI ? CW_META : 0);
}
int32_t buttons(SDL_MouseButtonFlags s) {
    return (s & SDL_BUTTON_LMASK ? 1 : 0) | (s & SDL_BUTTON_RMASK ? 2 : 0) | (s & SDL_BUTTON_MMASK ? 4 : 0) | (s & SDL_BUTTON_X1MASK ? 8 : 0) | (s & SDL_BUTTON_X2MASK ? 16 : 0);
}
}  // namespace

const char *cw_error(void) { return SDL_GetError(); }

cw_window *cw_create(const char *title, const char *app_id, int32_t width, int32_t height, bool software) {
    SDL_SetHint(SDL_HINT_VIDEO_DRIVER, SDL_getenv("SDL_VIDEO_DRIVER") ? SDL_getenv("SDL_VIDEO_DRIVER") : "wayland,x11");
    // Each device says one thing: a finger is no mouse, a mouse is no finger, and a pen is a mouse.
    SDL_SetHint(SDL_HINT_TOUCH_MOUSE_EVENTS, "0");
    SDL_SetHint(SDL_HINT_MOUSE_TOUCH_EVENTS, "0");
    SDL_SetHint(SDL_HINT_PEN_TOUCH_EVENTS, "0");
    SDL_SetHint(SDL_HINT_MOUSE_FOCUS_CLICKTHROUGH, "1");
    SDL_SetHint(SDL_HINT_IME_IMPLEMENTED_UI, "composition");       // we draw the composing text; the candidates are the system's
    SDL_SetAppMetadata(title, nullptr, app_id);
    if (!SDL_Init(SDL_INIT_VIDEO | SDL_INIT_EVENTS)) return nullptr;
    wakeEvent = SDL_RegisterEvents(1);
    auto w = new cw_window();
    SDL_WindowFlags flags = SDL_WINDOW_RESIZABLE | SDL_WINDOW_HIGH_PIXEL_DENSITY | SDL_WINDOW_HIDDEN;
    // Wayland: native surfaces lie below the window and show through transparent pixels. It can only be asked for now, and a
    // transparent window costs the compositor a blend of every pixel, so an app that places native surfaces asks for it:
    // COMPOSE_NATIVE_SURFACES=1 in its environment. Without it a LinuxExternalSurface on Wayland stays hidden under the window.
    const char *driver = SDL_GetCurrentVideoDriver();
    bool transparent = driver && SDL_strcmp(driver, "wayland") == 0 && SDL_getenv("COMPOSE_NATIVE_SURFACES");
    if (transparent) flags |= SDL_WINDOW_TRANSPARENT;
    if (!software) {
        SDL_GL_SetAttribute(SDL_GL_CONTEXT_PROFILE_MASK, SDL_GL_CONTEXT_PROFILE_ES);
        SDL_GL_SetAttribute(SDL_GL_CONTEXT_MAJOR_VERSION, 2);
        SDL_GL_SetAttribute(SDL_GL_STENCIL_SIZE, 8);
        SDL_GL_SetAttribute(SDL_GL_ALPHA_SIZE, transparent ? 8 : 0);
        w->window = SDL_CreateWindow(title, width, height, flags | SDL_WINDOW_OPENGL);
        if (w->window && !makeGpu(*w)) { SDL_DestroyWindow(w->window); w->window = nullptr; }
    }
    if (!w->window) w->window = SDL_CreateWindow(title, width, height, flags);
    if (!w->window) { delete w; return nullptr; }
    // dp are the desktop's logical units: its scale times them in pixels.
    float scale = SDL_GetWindowDisplayScale(w->window), pixel = SDL_GetWindowPixelDensity(w->window);
    if (scale > 0 && pixel > 0 && scale != pixel) SDL_SetWindowSize(w->window, int(width * scale / pixel), int(height * scale / pixel));
    // A screen smaller than what was asked for: the window fits it, with room for the title bar.
    SDL_Rect screen;
    int wide = 0, high = 0;
    if (SDL_GetDisplayUsableBounds(SDL_GetDisplayForWindow(w->window), &screen) && SDL_GetWindowSize(w->window, &wide, &high) && screen.w > 0 && screen.h > 40
        && (wide > screen.w || high > screen.h - 40))
        SDL_SetWindowSize(w->window, SDL_min(wide, screen.w), SDL_min(high, screen.h - 40));
    SDL_ShowWindow(w->window);
    return w;
}

void cw_destroy(cw_window *w) {
    w->surface = nullptr;
    w->context = nullptr;
    if (w->gl) SDL_GL_DestroyContext(w->gl);
    SDL_DestroyWindow(w->window);
    delete w;
    SDL_Quit();
}

bool cw_is_gpu(cw_window *w) { return w->context != nullptr; }

void cw_get_metrics(cw_window *w, cw_metrics *out) {
    SDL_GetWindowSizeInPixels(w->window, &out->width, &out->height);
    float scale = SDL_GetWindowDisplayScale(w->window);
    out->density = scale > 0 ? scale : 1;
    const SDL_DisplayMode *mode = SDL_GetCurrentDisplayMode(SDL_GetDisplayForWindow(w->window));
    out->refresh = mode && mode->refresh_rate > 1 ? mode->refresh_rate : 60;
    SDL_WindowFlags is = SDL_GetWindowFlags(w->window);
    out->placement = is & SDL_WINDOW_FULLSCREEN ? 2 : is & SDL_WINDOW_MAXIMIZED ? 1 : 0;
    float pixel = SDL_GetWindowPixelDensity(w->window);
    out->pixel = pixel > 0 ? pixel : 1;
}

void cw_native_window(cw_window *w, cw_native *out) {
    *out = {};
    SDL_PropertiesID properties = SDL_GetWindowProperties(w->window);
    if (void *display = SDL_GetPointerProperty(properties, SDL_PROP_WINDOW_WAYLAND_DISPLAY_POINTER, nullptr)) {
        void *surface = SDL_GetPointerProperty(properties, SDL_PROP_WINDOW_WAYLAND_SURFACE_POINTER, nullptr);
        // Opaque, or drawn without a GPU: a surface below could not be seen.
        if (surface && w->context && (SDL_GetWindowFlags(w->window) & SDL_WINDOW_TRANSPARENT)) *out = {CW_NATIVE_WAYLAND, display, (uintptr_t)surface};
    } else if (void *x = SDL_GetPointerProperty(properties, SDL_PROP_WINDOW_X11_DISPLAY_POINTER, nullptr)) {
        Sint64 window = SDL_GetNumberProperty(properties, SDL_PROP_WINDOW_X11_WINDOW_NUMBER, 0);
        if (window) *out = {CW_NATIVE_X11, x, (uintptr_t)window};
    }
}

bool cw_wait(cw_window *w, cw_event *out, int32_t timeout) {
    SDL_Event e;
    *out = {};
    if (choosing > 0 && (timeout < 0 || timeout > 50)) timeout = 50;
    if (!SDL_WaitEventTimeout(&e, timeout)) return false;
    out->time = monotonicMs() - int64_t(SDL_GetTicksNS() - e.common.timestamp) / 1000000;
    float pixel = SDL_GetWindowPixelDensity(w->window);
    int width = 0, height = 0;
    SDL_GetWindowSizeInPixels(w->window, &width, &height);
    if (e.type == wakeEvent) { out->type = CW_WAKE; return true; }
    switch (e.type) {
        case SDL_EVENT_QUIT: case SDL_EVENT_WINDOW_CLOSE_REQUESTED: out->type = CW_CLOSE; break;
        case SDL_EVENT_WINDOW_RESIZED: case SDL_EVENT_WINDOW_PIXEL_SIZE_CHANGED: case SDL_EVENT_WINDOW_DISPLAY_SCALE_CHANGED:
        case SDL_EVENT_WINDOW_DISPLAY_CHANGED: case SDL_EVENT_WINDOW_ENTER_FULLSCREEN: case SDL_EVENT_WINDOW_LEAVE_FULLSCREEN: out->type = CW_METRICS; break;
        case SDL_EVENT_WINDOW_EXPOSED: out->type = CW_EXPOSED; break;
        case SDL_EVENT_WINDOW_SHOWN: out->type = CW_SHOWN; break;
        case SDL_EVENT_WINDOW_HIDDEN: case SDL_EVENT_WINDOW_OCCLUDED: out->type = CW_HIDDEN; break;
        case SDL_EVENT_WINDOW_MINIMIZED: out->type = CW_MINIMIZED; break;
        case SDL_EVENT_WINDOW_RESTORED: case SDL_EVENT_WINDOW_MAXIMIZED: out->type = CW_RESTORED; break;
        case SDL_EVENT_WINDOW_FOCUS_GAINED: out->type = CW_FOCUS; break;
        case SDL_EVENT_WINDOW_FOCUS_LOST: out->type = CW_BLUR; break;
        case SDL_EVENT_SYSTEM_THEME_CHANGED: out->type = CW_THEME; break;
        case SDL_EVENT_WINDOW_MOUSE_LEAVE: out->type = CW_LEAVE; break;
        case SDL_EVENT_MOUSE_MOTION:
            if (e.motion.which == SDL_TOUCH_MOUSEID) return true;
            out->type = CW_MOTION; out->x = e.motion.x * pixel; out->y = e.motion.y * pixel; out->code = buttons(e.motion.state); out->mods = meta(SDL_GetModState()); break;
        case SDL_EVENT_MOUSE_BUTTON_DOWN: case SDL_EVENT_MOUSE_BUTTON_UP: {
            if (e.button.which == SDL_TOUCH_MOUSEID) return true;
            out->type = e.button.down ? CW_DOWN : CW_UP; out->x = e.button.x * pixel; out->y = e.button.y * pixel;
            // The buttons held after this one, and which one it was.
            out->code = buttons(SDL_GetMouseState(nullptr, nullptr));
            int32_t changed = buttons(SDL_BUTTON_MASK(e.button.button));
            out->code = e.button.down ? out->code | changed : out->code & ~changed;
            out->id = changed; out->mods = meta(SDL_GetModState()); break;
        }
        case SDL_EVENT_MOUSE_WHEEL:
            out->type = CW_WHEEL; out->x = e.wheel.x; out->y = -e.wheel.y; out->mods = meta(SDL_GetModState());
            { float mx = e.wheel.mouse_x, my = e.wheel.mouse_y; out->id = (int64_t(int32_t(mx * pixel)) << 32) | uint32_t(int32_t(my * pixel)); }
            break;
        case SDL_EVENT_KEY_DOWN: case SDL_EVENT_KEY_UP: {
            out->type = e.key.down ? CW_KEY_DOWN : CW_KEY_UP;
            out->code = androidKey(e.key.key); out->mods = meta(e.key.mod) | (e.key.repeat ? CW_REPEAT : 0);
            SDL_Keycode typed = SDL_GetKeyFromScancode(e.key.scancode, e.key.mod, false);
            if (typed >= 32 && typed != 127 && !(typed & (SDLK_SCANCODE_MASK | SDLK_EXTENDED_MASK))) out->unicode = typed;
            out->id = e.key.repeat ? 1 : 0;
            break;
        }
        case SDL_EVENT_TEXT_INPUT: w->text = e.text.text; out->type = CW_TEXT; out->text = w->text.c_str(); break;
        case SDL_EVENT_TEXT_EDITING: w->text = e.edit.text; out->type = CW_EDITING; out->text = w->text.c_str(); out->code = e.edit.start; break;
        case SDL_EVENT_FINGER_DOWN: case SDL_EVENT_FINGER_UP: case SDL_EVENT_FINGER_MOTION: case SDL_EVENT_FINGER_CANCELED: {
            // A touchpad's fingers move the pointer and scroll; they are not touches of the window.
            SDL_TouchDeviceType device = SDL_GetTouchDeviceType(e.tfinger.touchID);
            if (device == SDL_TOUCH_DEVICE_INDIRECT_ABSOLUTE || device == SDL_TOUCH_DEVICE_INDIRECT_RELATIVE) return true;
            out->type = e.type == SDL_EVENT_FINGER_DOWN ? CW_FINGER_DOWN : e.type == SDL_EVENT_FINGER_UP ? CW_FINGER_UP
                : e.type == SDL_EVENT_FINGER_MOTION ? CW_FINGER_MOVE : CW_FINGER_CANCEL;
            out->id = int64_t(e.tfinger.fingerID); out->x = e.tfinger.x * width; out->y = e.tfinger.y * height; out->pressure = e.tfinger.pressure; break;
        }
        case SDL_EVENT_DROP_FILE: case SDL_EVENT_DROP_TEXT:
            w->text = e.drop.data ? e.drop.data : ""; out->type = e.type == SDL_EVENT_DROP_FILE ? CW_DROP_FILE : CW_DROP_TEXT;
            out->text = w->text.c_str(); out->x = e.drop.x * pixel; out->y = e.drop.y * pixel; break;
        case SDL_EVENT_DROP_COMPLETE: out->type = CW_DROP_END; break;
        default: break;
    }
    return true;
}

void cw_wake(void) {
    SDL_Event e{};
    e.type = wakeEvent;
    SDL_PushEvent(&e);
}
void cw_watch(int fd) {
    drained = SDL_CreateSemaphore(0);
    std::thread([fd] {
        pollfd p{fd, POLLIN, 0};
        for (;;) {
            // The queue leaves its eventfd to us: unread, it stays readable and the loop never rests.
            uint64_t posted;
            if (poll(&p, 1, -1) <= 0 || read(fd, &posted, sizeof posted) < 0) continue;
            cw_wake();
            SDL_WaitSemaphore(drained);
        }
    }).detach();
}
void cw_watch_done(void) { if (drained) SDL_SignalSemaphore(drained); }

bool cw_draw(cw_window *w, sc_player *player, uint32_t background, const char *png, cw_times *times) {
    if (times) *times = {};
    int width = 0, height = 0;
    SDL_GetWindowSizeInPixels(w->window, &width, &height);
    if (width <= 0 || height <= 0) return false;
    if (w->context && w->context->abandoned()) {      // a GPU reset or a driver restart: the context is made again
        w->surface = nullptr; w->context = nullptr;
        if (w->gl) { SDL_GL_DestroyContext(w->gl); w->gl = nullptr; }
        if (!makeGpu(*w)) return false;
    }
    makeSurface(*w, width, height);
    if (!w->surface) return false;
    if (w->context) w->context->resetContext();      // others may have used the context, a video for one
    sc::drawRoots(player, w->surface->getCanvas(), background);
    bool written = true;
    if (png) {
        SkBitmap bitmap;
        SkFILEWStream out(png);
        written = bitmap.tryAllocPixels(SkImageInfo::MakeN32Premul(width, height)) && w->surface->readPixels(bitmap, 0, 0) && out.isValid()
            && SkPngEncoder::Encode(&out, bitmap.pixmap(), {});
    }
    if (w->context) {
        Uint64 start = SDL_GetTicksNS();
        w->context->flushAndSubmit(w->surface.get(), times ? GrSyncCpu::kYes : GrSyncCpu::kNo);
        Uint64 done = SDL_GetTicksNS();
        SDL_GL_SwapWindow(w->window);
        if (times) *times = {int64_t(done - start), int64_t(SDL_GetTicksNS() - done)};
    } else {
        SkPixmap pixels;
        SDL_Surface *screen = SDL_GetWindowSurface(w->window);
        if (!screen || !w->surface->peekPixels(&pixels)) return false;
        SDL_ConvertPixels(std::min(width, screen->w), std::min(height, screen->h), SDL_PIXELFORMAT_ARGB8888, pixels.addr(), int(pixels.rowBytes()),
                          screen->format, screen->pixels, screen->pitch);
        Uint64 done = SDL_GetTicksNS();
        SDL_UpdateWindowSurface(w->window);
        if (times) times->wait_ns = int64_t(SDL_GetTicksNS() - done);
    }
    return written;
}

void cw_set_title(cw_window *w, const char *title) { SDL_SetWindowTitle(w->window, title); }
bool cw_set_icon(cw_window *w, const char *path) {
    auto data = SkData::MakeFromFileName(path);
    if (!data) return false;
    const SkCodecs::Decoder decoders[] = {SkPngDecoder::Decoder()};
    auto codec = SkCodec::MakeFromData(data, decoders);
    if (!codec) return false;
    auto info = codec->getInfo().makeColorType(kBGRA_8888_SkColorType).makeAlphaType(kUnpremul_SkAlphaType);
    SkBitmap bitmap;
    if (!bitmap.tryAllocPixels(info) || codec->getPixels(info, bitmap.getPixels(), bitmap.rowBytes()) != SkCodec::kSuccess) return false;
    SDL_Surface *icon = SDL_CreateSurfaceFrom(info.width(), info.height(), SDL_PIXELFORMAT_ARGB8888, bitmap.getPixels(), int(bitmap.rowBytes()));
    bool ok = icon && SDL_SetWindowIcon(w->window, icon);
    SDL_DestroySurface(icon);
    return ok;
}
void cw_set_fullscreen(cw_window *w, bool on) { SDL_SetWindowFullscreen(w->window, on); }
void cw_set_minimized(cw_window *w, bool on) { on ? SDL_MinimizeWindow(w->window) : SDL_RestoreWindow(w->window); }
void cw_set_maximized(cw_window *w, bool on) { on ? SDL_MaximizeWindow(w->window) : SDL_RestoreWindow(w->window); }
void cw_resize(cw_window *w, int32_t width, int32_t height) {
    float scale = SDL_GetWindowDisplayScale(w->window), pixel = SDL_GetWindowPixelDensity(w->window), f = scale > 0 && pixel > 0 ? scale / pixel : 1;
    SDL_SetWindowSize(w->window, int(width * f), int(height * f));
}
void cw_set_cursor(int32_t icon) {
    static const SDL_SystemCursor kinds[4] = {SDL_SYSTEM_CURSOR_DEFAULT, SDL_SYSTEM_CURSOR_TEXT, SDL_SYSTEM_CURSOR_POINTER, SDL_SYSTEM_CURSOR_CROSSHAIR};
    if (icon < 0 || icon > 3) icon = 0;
    if (!cursors[icon]) cursors[icon] = SDL_CreateSystemCursor(kinds[icon]);
    if (cursors[icon]) SDL_SetCursor(cursors[icon]);
}
char *cw_clipboard_get(bool primary) { return primary ? SDL_GetPrimarySelectionText() : SDL_GetClipboardText(); }
void cw_clipboard_set(bool primary, const char *text) { primary ? SDL_SetPrimarySelectionText(text) : SDL_SetClipboardText(text); }
void cw_free(char *text) { SDL_free(text); }
void cw_text_input(cw_window *w, bool on) {
    if (on != SDL_TextInputActive(w->window)) on ? SDL_StartTextInput(w->window) : SDL_StopTextInput(w->window);
}
void cw_text_reset(cw_window *w) {
    if (!SDL_TextInputActive(w->window)) return;
    SDL_ClearComposition(w->window);
    // Not every video driver can clear: stopping and starting does it on all of them.
    SDL_StopTextInput(w->window);
    SDL_StartTextInput(w->window);
}
void cw_text_area(cw_window *w, int32_t x, int32_t y, int32_t width, int32_t height) {
    float pixel = SDL_GetWindowPixelDensity(w->window);
    if (pixel <= 0) pixel = 1;
    SDL_Rect r{int(x / pixel), int(y / pixel), int(width / pixel), int(height / pixel)};
    SDL_SetTextInputArea(w->window, &r, 0);
}
bool cw_is_dark(void) { return SDL_GetSystemTheme() == SDL_SYSTEM_THEME_DARK; }
bool cw_open_url(const char *url) { return SDL_OpenURL(url); }
void cw_choose_files(cw_window *w, int32_t kind, bool many, const char *const *names, const char *const *patterns, int32_t filters,
                     const char *location, cw_files_done done, void *user) {
    auto choice = new Choice{{names, names + filters}, {patterns, patterns + filters}, {}, location ? location : "", done, user};
    for (int32_t i = 0; i < filters; i++) choice->filters.push_back({choice->names[i].c_str(), choice->patterns[i].c_str()});
    const SDL_DialogFileFilter *list = filters ? choice->filters.data() : nullptr;
    const char *start = location ? choice->location.c_str() : nullptr;
    choosing++;
    if (kind == 1) SDL_ShowSaveFileDialog(chosen, choice, w->window, list, filters, start);
    else if (kind == 2) SDL_ShowOpenFolderDialog(chosen, choice, w->window, start, many);
    else SDL_ShowOpenFileDialog(chosen, choice, w->window, list, filters, start, many);
}

#else
cw_window *cw_create(const char *, const char *, int32_t, int32_t, bool) { return nullptr; }
const char *cw_error(void) { return "This was built without SDL. Get it with swift-multiplatform-tools/Linux/get-sdl.sh and build with swift-multiplatform linux."; }
void cw_destroy(cw_window *) {}
bool cw_is_gpu(cw_window *) { return false; }
void cw_get_metrics(cw_window *, cw_metrics *) {}
void cw_native_window(cw_window *, cw_native *out) { *out = {}; }
bool cw_wait(cw_window *, cw_event *, int32_t) { return false; }
void cw_wake(void) {}
void cw_watch(int) {}
void cw_watch_done(void) {}
bool cw_draw(cw_window *, sc_player *, uint32_t, const char *, cw_times *) { return false; }
void cw_set_title(cw_window *, const char *) {}
bool cw_set_icon(cw_window *, const char *) { return false; }
void cw_set_fullscreen(cw_window *, bool) {}
void cw_set_minimized(cw_window *, bool) {}
void cw_set_maximized(cw_window *, bool) {}
void cw_resize(cw_window *, int32_t, int32_t) {}
void cw_set_cursor(int32_t) {}
char *cw_clipboard_get(bool) { return nullptr; }
void cw_clipboard_set(bool, const char *) {}
void cw_free(char *) {}
void cw_text_input(cw_window *, bool) {}
void cw_text_reset(cw_window *) {}
void cw_text_area(cw_window *, int32_t, int32_t, int32_t, int32_t) {}
bool cw_is_dark(void) { return false; }
bool cw_open_url(const char *) { return false; }
void cw_choose_files(cw_window *, int32_t, bool, const char *const *, const char *const *, int32_t, const char *, cw_files_done done, void *user) {
    done(user, nullptr, -1);
}
#endif
