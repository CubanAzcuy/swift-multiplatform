// SPDX-License-Identifier: Apache-2.0
// The C face of the Linux window: SDL3 opens it, Skia draws into it with OpenGL ES, or into memory when there is none.
// Everything is called on the main thread, except cw_wake. Without SDL at build time cw_create returns null.
#pragma once
#include <stdbool.h>
#include <stdint.h>
#ifdef __cplusplus
extern "C" {
#endif

typedef struct cw_window cw_window;

enum {
    CW_NONE = 0, CW_CLOSE, CW_WAKE, CW_METRICS, CW_EXPOSED, CW_SHOWN, CW_HIDDEN, CW_MINIMIZED, CW_RESTORED, CW_FOCUS, CW_BLUR, CW_THEME,
    CW_MOTION, CW_DOWN, CW_UP, CW_LEAVE, CW_WHEEL, CW_KEY_DOWN, CW_KEY_UP, CW_TEXT, CW_EDITING, CW_FINGER_DOWN, CW_FINGER_UP, CW_FINGER_MOVE, CW_FINGER_CANCEL,
    // From another app: a file or a text let go here (`text`), and the end of what came together.
    CW_DROP_FILE, CW_DROP_TEXT, CW_DROP_END
};
// Modifiers, as Android's meta state has them.
enum { CW_SHIFT = 1, CW_ALT = 2, CW_CTRL = 0x1000, CW_META = 0x10000 };
// Set in `mods` of a key that repeats because it is held; ComposeView.key counts repeats in bits 24 and 25.
enum { CW_REPEAT = 1 << 24 };

typedef struct {
    int32_t type;
    // Buttons: PointerButtons bits (primary 1, secondary 2, tertiary 4). Keys: Android's key code.
    // Editing: the caret in the composing text, in characters (code points), -1 when the input method shows none.
    int32_t code;
    int32_t mods;
    // Keys: the character of the key, 0 when it types none.
    uint32_t unicode;
    // Pixels for the pointer and fingers, notches for the wheel (right and down are positive).
    float x, y;
    float pressure;
    int64_t id;
    // Milliseconds on CLOCK_MONOTONIC.
    int64_t time;
    // Text and editing, valid until the next call of cw_wait.
    const char *text;
} cw_event;

typedef struct {
    int32_t width, height;      // pixels
    float density;              // pixels per dp
    float refresh;              // frames per second
    // What the window is now, whoever asked for it: 0 floating, 1 maximised, 2 full screen.
    int32_t placement;
    // Pixels per unit of the window system: what positions inside the window are counted in (1 on X11).
    float pixel;
} cw_metrics;

// `width` and `height` are dp. `software` keeps the GPU out.
cw_window *cw_create(const char *title, const char *app_id, int32_t width, int32_t height, bool software);
void cw_destroy(cw_window *window);
const char *cw_error(void);
bool cw_is_gpu(cw_window *window);
void cw_get_metrics(cw_window *window, cw_metrics *out);

// Waits up to `timeout_ms` (-1: until something happens) and fills `event`; false when nothing came.
bool cw_wait(cw_window *window, cw_event *event, int32_t timeout_ms);
// Wakes cw_wait with CW_WAKE; safe from any thread.
void cw_wake(void);
// A thread that turns "the descriptor can be read" into CW_WAKE, then waits for cw_watch_done: libdispatch's main queue.
void cw_watch(int fd);
void cw_watch_done(void);

// Draws the last frame of `player` over `background` (0xAARRGGBB) and shows it. `png`: also writes the picture there.
// `times`, when the app watches its frames: the GPU's work is waited for, so that it can be timed.
struct sc_player;
typedef struct { int64_t gpu_ns, wait_ns; } cw_times;       // wait: showing the frame, which waits for the display
bool cw_draw(cw_window *window, struct sc_player *player, uint32_t background, const char *png, cw_times *times);

void cw_set_title(cw_window *window, const char *title);
bool cw_set_icon(cw_window *window, const char *png);
void cw_set_fullscreen(cw_window *window, bool on);
void cw_set_minimized(cw_window *window, bool on);
void cw_set_maximized(cw_window *window, bool on);
void cw_resize(cw_window *window, int32_t width, int32_t height);
// Pointer icons, in the order of ComposeView.pointerIconCode: arrow, text, hand, crosshair.
void cw_set_cursor(int32_t icon);
// The clipboard's text, or the primary selection's (selected text, pasted with the middle button). Free what get returns with cw_free.
char *cw_clipboard_get(bool primary);
void cw_clipboard_set(bool primary, const char *text);
void cw_free(char *text);
// Text input: on or off, and where the caret is in pixels, for the input method's candidate window.
void cw_text_input(cw_window *window, bool on);
// Drops what the input method is composing.
void cw_text_reset(cw_window *window);
void cw_text_area(cw_window *window, int32_t x, int32_t y, int32_t width, int32_t height);
bool cw_is_dark(void);
// False when the desktop could not be asked.
bool cw_open_url(const char *url);

// The desktop's file dialog over the window. `kind`: 0 open, 1 save, 2 folder. A filter is a name and "png;jpg" or "*".
// `location`: the folder or file to start at, or null. `done` is called once, maybe on another thread: `count` files (0 when
// the user closed the dialog), or -1 when none could be shown. The strings are copied; `files` is valid only during `done`.
typedef void (*cw_files_done)(void *user, const char *const *files, int32_t count);
void cw_choose_files(cw_window *window, int32_t kind, bool many, const char *const *names, const char *const *patterns, int32_t filters,
                     const char *location, cw_files_done done, void *user);

// Native surfaces inside the window (surface.cpp): what a video or another renderer draws into itself. On Wayland a
// subsurface below the window's surface, seen where the window's pixels are transparent; on X11 a child window above it,
// shaped to what is to be seen. Neither takes input. Positions take effect with the next cw_draw.
enum { CW_NATIVE_NONE = 0, CW_NATIVE_WAYLAND = 1, CW_NATIVE_X11 = 2 };
typedef struct {
    int32_t kind;
    void *display;          // wl_display* or X11's Display*
    uintptr_t window;       // the window's wl_surface* or X11 Window
} cw_native;
void cw_native_window(cw_window *window, cw_native *out);

typedef struct cw_surface cw_surface;
// `existing`: a wl_surface* (without a role) or X11 Window of the app's to place, or 0 to make one. Null when it can't be done.
cw_surface *cw_surface_create(const cw_native *window, uintptr_t existing);
uintptr_t cw_surface_handle(const cw_surface *surface);
// The surface may be drawn with more pixels than its size in window units (wp_viewport), so it is sharp at any scale.
bool cw_surface_scales(const cw_surface *surface);
// `shape`: on X11 the parts to show, as x, y, width, height each, from the surface's corner. Wayland ignores it.
void cw_surface_place(cw_surface *surface, int32_t x, int32_t y, int32_t width, int32_t height, const int32_t *shape, int32_t shapes);
// Takes it off the screen until the next place. Whatever draws into it has to have stopped.
void cw_surface_hide(cw_surface *surface);
// Bottom to top.
void cw_surface_stack(cw_surface *const *surfaces, int32_t count);
// An app's own surface is given back, not destroyed.
void cw_surface_destroy(cw_surface *surface);
// Reads what the compositor sent about the surfaces. Call once a frame.
void cw_surface_dispatch(const cw_native *window);

#ifdef __cplusplus
}
#endif
