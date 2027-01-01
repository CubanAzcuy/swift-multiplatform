// SPDX-License-Identifier: Apache-2.0
// Native surfaces inside the Linux window. libwayland-client, libX11 and libXext are loaded when first needed, and the few
// declarations used are written out here, so building needs none of their headers and a program links none of them.
#include "include/ComposeWindow.h"

#if COMPOSE_SDL && defined(__linux__)
#include <dlfcn.h>
#include <cstring>

namespace {

// Wayland (wayland-util.h, wayland-client-core.h; the numbers are the protocol's and never change).
struct wl_interface;
struct wl_message { const char *name; const char *signature; const wl_interface **types; };
struct wl_interface { const char *name; int version; int method_count; const wl_message *methods; int event_count; const wl_message *events; };
constexpr uint32_t destroyProxy = 1;      // WL_MARSHAL_FLAG_DESTROY

struct Wayland {
    void *(*marshal)(void *proxy, uint32_t opcode, const wl_interface *, uint32_t version, uint32_t flags, ...);
    uint32_t (*version)(void *proxy);
    int (*listen)(void *proxy, const void *listener, void *data);
    void (*destroy)(void *proxy);
    void (*setQueue)(void *proxy, void *queue);
    void *(*wrap)(void *proxy);
    void (*unwrap)(void *wrapper);
    void *(*createQueue)(void *display);
    int (*roundtrip)(void *display, void *queue);
    int (*dispatch)(void *display, void *queue);
    int (*flush)(void *display);
    const wl_interface *registry, *compositor, *subcompositor, *subsurface, *surface, *region;

    // What was bound, once for the process: SDL has one display.
    void *display, *queue, *theCompositor, *theSubcompositor, *theViewporter;
};
Wayland wl;

// wp_viewporter (viewporter.xml), which libwayland does not have. It scales a surface to a size in window units.
const wl_interface *noTypes[4];
const wl_message viewportRequests[] = {{"destroy", "", noTypes}, {"set_source", "ffff", noTypes}, {"set_destination", "ii", noTypes}};
const wl_interface viewportInterface = {"wp_viewport", 1, 3, viewportRequests, 0, nullptr};
const wl_interface *getViewportTypes[2] = {&viewportInterface, nullptr};      // the second is wl_surface, filled in when loaded
const wl_message viewporterRequests[] = {{"destroy", "", noTypes}, {"get_viewport", "no", getViewportTypes}};
const wl_interface viewporterInterface = {"wp_viewporter", 1, 2, viewporterRequests, 0, nullptr};

template <typename T> bool find(void *library, const char *name, T &out) { out = reinterpret_cast<T>(dlsym(library, name)); return out != nullptr; }

bool loadWayland() {
    static void *library = dlopen("libwayland-client.so.0", RTLD_NOW | RTLD_LOCAL);
    static bool loaded = library
        && find(library, "wl_proxy_marshal_flags", wl.marshal) && find(library, "wl_proxy_get_version", wl.version)
        && find(library, "wl_proxy_add_listener", wl.listen) && find(library, "wl_proxy_destroy", wl.destroy)
        && find(library, "wl_proxy_set_queue", wl.setQueue) && find(library, "wl_proxy_create_wrapper", wl.wrap)
        && find(library, "wl_proxy_wrapper_destroy", wl.unwrap) && find(library, "wl_display_create_queue", wl.createQueue)
        && find(library, "wl_display_roundtrip_queue", wl.roundtrip) && find(library, "wl_display_dispatch_queue_pending", wl.dispatch)
        && find(library, "wl_display_flush", wl.flush) && find(library, "wl_registry_interface", wl.registry)
        && find(library, "wl_compositor_interface", wl.compositor) && find(library, "wl_subcompositor_interface", wl.subcompositor)
        && find(library, "wl_subsurface_interface", wl.subsurface) && find(library, "wl_surface_interface", wl.surface)
        && find(library, "wl_region_interface", wl.region);
    if (loaded) getViewportTypes[1] = wl.surface;
    return loaded;
}

void *bindGlobal(void *registry, uint32_t name, const wl_interface *interface, uint32_t version) {
    return wl.marshal(registry, 0 /* wl_registry.bind */, interface, version, 0, name, interface->name, version, nullptr);
}
void onGlobal(void *, void *registry, uint32_t name, const char *interface, uint32_t version) {
    if (!strcmp(interface, "wl_compositor")) wl.theCompositor = bindGlobal(registry, name, wl.compositor, version < 4 ? version : 4);
    else if (!strcmp(interface, "wl_subcompositor")) wl.theSubcompositor = bindGlobal(registry, name, wl.subcompositor, 1);
    else if (!strcmp(interface, "wp_viewporter")) wl.theViewporter = bindGlobal(registry, name, &viewporterInterface, 1);
}
void onGlobalRemove(void *, void *, uint32_t) {}
struct RegistryListener { void (*global)(void *, void *, uint32_t, const char *, uint32_t); void (*remove)(void *, void *, uint32_t); };
const RegistryListener registryListener = {onGlobal, onGlobalRemove};

// On a queue of its own, so that nothing of SDL's is read here and SDL reads nothing of these.
bool connectWayland(void *display) {
    if (!loadWayland()) return false;
    if (wl.display == display) return wl.theCompositor && wl.theSubcompositor;
    wl.display = display;
    wl.theCompositor = wl.theSubcompositor = wl.theViewporter = nullptr;
    wl.queue = wl.createQueue(display);
    void *wrapper = wl.wrap(display);
    if (!wl.queue || !wrapper) return false;
    wl.setQueue(wrapper, wl.queue);
    void *registry = wl.marshal(wrapper, 1 /* wl_display.get_registry */, wl.registry, wl.version(wrapper), 0, nullptr);
    wl.unwrap(wrapper);
    if (!registry) return false;
    wl.listen(registry, &registryListener, nullptr);
    wl.roundtrip(display, wl.queue);
    wl.destroy(registry);
    return wl.theCompositor && wl.theSubcompositor;
}

// X11 (Xlib.h, shape.h).
struct XRectangle { short x, y; unsigned short width, height; };
struct X11 {
    unsigned long (*create)(void *, unsigned long parent, int, int, unsigned, unsigned, unsigned border, unsigned long borderPixel, unsigned long background);
    int (*destroy)(void *, unsigned long);
    int (*map)(void *, unsigned long);
    int (*unmap)(void *, unsigned long);
    int (*moveResize)(void *, unsigned long, int, int, unsigned, unsigned);
    int (*reparent)(void *, unsigned long, unsigned long parent, int, int);
    int (*raise)(void *, unsigned long);
    unsigned long (*rootOf)(void *);
    int (*sync)(void *, int);
    int (*flush)(void *);
    void (*shape)(void *, unsigned long, int kind, int x, int y, XRectangle *, int count, int operation, int ordering);
};
X11 x11;

bool loadX11() {
    static void *library = dlopen("libX11.so.6", RTLD_NOW | RTLD_LOCAL), *extensions = dlopen("libXext.so.6", RTLD_NOW | RTLD_LOCAL);
    static bool loaded = library && extensions
        && find(library, "XCreateSimpleWindow", x11.create) && find(library, "XDestroyWindow", x11.destroy)
        && find(library, "XMapWindow", x11.map) && find(library, "XUnmapWindow", x11.unmap)
        && find(library, "XMoveResizeWindow", x11.moveResize) && find(library, "XReparentWindow", x11.reparent)
        && find(library, "XRaiseWindow", x11.raise) && find(library, "XDefaultRootWindow", x11.rootOf)
        && find(library, "XSync", x11.sync) && find(library, "XFlush", x11.flush)
        && find(extensions, "XShapeCombineRectangles", x11.shape);
    return loaded;
}
constexpr int shapeBounding = 0, shapeInput = 2, shapeSet = 0;
}  // namespace

struct cw_surface {
    int32_t kind = CW_NATIVE_NONE;
    void *display = nullptr;
    bool own = true;                                              // made here, not the app's
    void *surface = nullptr, *subsurface = nullptr, *viewport = nullptr, *parent = nullptr;      // Wayland
    unsigned long window = 0;                                     // X11
    bool mapped = false;
};

cw_surface *cw_surface_create(const cw_native *native, uintptr_t existing) {
    if (native->kind == CW_NATIVE_WAYLAND) {
        if (!connectWayland(native->display)) return nullptr;
        auto s = new cw_surface();
        s->kind = native->kind; s->display = native->display; s->own = existing == 0; s->parent = (void *)native->window;
        s->surface = existing ? (void *)existing
            : wl.marshal(wl.theCompositor, 0 /* create_surface */, wl.surface, wl.version(wl.theCompositor), 0, nullptr);
        s->subsurface = wl.marshal(wl.theSubcompositor, 1 /* get_subsurface */, wl.subsurface, 1, 0, nullptr, s->surface, s->parent);
        wl.marshal(s->subsurface, 3 /* place_below */, nullptr, 1, 0, s->parent);
        // What draws into it shows each picture when it is ready, whether or not the window draws.
        wl.marshal(s->subsurface, 5 /* set_desync */, nullptr, 1, 0);
        // An empty input region: the pointer goes to the window, and so to Compose.
        void *nothing = wl.marshal(wl.theCompositor, 1 /* create_region */, wl.region, wl.version(wl.theCompositor), 0, nullptr);
        wl.marshal(s->surface, 5 /* set_input_region */, nullptr, wl.version(s->surface), 0, nothing);
        wl.marshal(nothing, 0 /* destroy */, nullptr, wl.version(nothing), destroyProxy);
        // The app's own surface keeps its scaling to itself: it may have a viewport already, and a second one is an error.
        if (s->own && wl.theViewporter)
            s->viewport = wl.marshal(wl.theViewporter, 1 /* get_viewport */, &viewportInterface, 1, 0, nullptr, s->surface);
        wl.flush(s->display);
        return s;
    }
    if (native->kind == CW_NATIVE_X11) {
        if (!loadX11()) return nullptr;
        auto s = new cw_surface();
        s->kind = native->kind; s->display = native->display; s->own = existing == 0;
        if (existing) { s->window = existing; x11.reparent(s->display, s->window, native->window, 0, 0); }
        else s->window = x11.create(s->display, native->window, 0, 0, 1, 1, 0, 0, 0);
        XRectangle none{0, 0, 0, 0};
        x11.shape(s->display, s->window, shapeInput, 0, 0, &none, 0, shapeSet, 0);
        x11.sync(s->display, 0);      // it exists before another connection, a player's, hears of it
        return s;
    }
    return nullptr;
}

uintptr_t cw_surface_handle(const cw_surface *s) { return s->kind == CW_NATIVE_X11 ? (uintptr_t)s->window : (uintptr_t)s->surface; }
bool cw_surface_scales(const cw_surface *s) { return s->viewport != nullptr; }

void cw_surface_place(cw_surface *s, int32_t x, int32_t y, int32_t width, int32_t height, const int32_t *shape, int32_t shapes) {
    if (width <= 0 || height <= 0) return;
    if (s->kind == CW_NATIVE_WAYLAND) {
        // The position waits for the window's commit, so it changes with the hole. The size waits for the surface's own.
        wl.marshal(s->subsurface, 1 /* set_position */, nullptr, 1, 0, x, y);
        if (s->viewport) wl.marshal(s->viewport, 2 /* set_destination */, nullptr, 1, 0, width, height);
    } else {
        x11.moveResize(s->display, s->window, x, y, unsigned(width), unsigned(height));
        XRectangle parts[64];
        int count = shapes < 64 ? shapes : 64;
        for (int i = 0; i < count; i++)
            parts[i] = {short(shape[i * 4]), short(shape[i * 4 + 1]), (unsigned short)shape[i * 4 + 2], (unsigned short)shape[i * 4 + 3]};
        x11.shape(s->display, s->window, shapeBounding, 0, 0, parts, count, shapeSet, 0);
        if (!s->mapped) x11.map(s->display, s->window);
        x11.flush(s->display);
    }
    s->mapped = true;
}

void cw_surface_hide(cw_surface *s) {
    if (!s->mapped) return;
    s->mapped = false;
    if (s->kind == CW_NATIVE_WAYLAND) {
        wl.marshal(s->surface, 1 /* attach */, nullptr, wl.version(s->surface), 0, nullptr, 0, 0);
        wl.marshal(s->surface, 6 /* commit */, nullptr, wl.version(s->surface), 0);
        wl.flush(s->display);
    } else {
        x11.unmap(s->display, s->window);
        x11.flush(s->display);
    }
}

void cw_surface_stack(cw_surface *const *surfaces, int32_t count) {
    for (int i = 0; i < count; i++) {
        cw_surface *s = surfaces[i];
        // Each goes just below the window, above those before it.
        if (s->kind == CW_NATIVE_WAYLAND) wl.marshal(s->subsurface, 3 /* place_below */, nullptr, 1, 0, s->parent);
        else x11.raise(s->display, s->window);
    }
}

void cw_surface_destroy(cw_surface *s) {
    if (s->kind == CW_NATIVE_WAYLAND) {
        if (s->viewport) wl.marshal(s->viewport, 0 /* destroy */, nullptr, 1, destroyProxy);
        wl.marshal(s->subsurface, 0 /* destroy */, nullptr, 1, destroyProxy);
        if (s->own) wl.marshal(s->surface, 0 /* destroy */, nullptr, wl.version(s->surface), destroyProxy);
        wl.flush(s->display);
    } else {
        if (s->own) x11.destroy(s->display, s->window);
        else { x11.unmap(s->display, s->window); x11.reparent(s->display, s->window, x11.rootOf(s->display), 0, 0); }
        x11.flush(s->display);
    }
    delete s;
}

void cw_surface_dispatch(const cw_native *native) {
    if (native->kind == CW_NATIVE_WAYLAND && wl.queue && wl.display == native->display) wl.dispatch(wl.display, wl.queue);
}

#else
struct cw_surface {};
cw_surface *cw_surface_create(const cw_native *, uintptr_t) { return nullptr; }
uintptr_t cw_surface_handle(const cw_surface *) { return 0; }
bool cw_surface_scales(const cw_surface *) { return false; }
void cw_surface_place(cw_surface *, int32_t, int32_t, int32_t, int32_t, const int32_t *, int32_t) {}
void cw_surface_hide(cw_surface *) {}
void cw_surface_stack(cw_surface *const *, int32_t) {}
void cw_surface_destroy(cw_surface *) {}
void cw_surface_dispatch(const cw_native *) {}
#endif
