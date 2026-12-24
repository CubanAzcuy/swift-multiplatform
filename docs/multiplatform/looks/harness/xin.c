// xin: mouse, keys and pictures for an X server by XTEST. One command per argument:
// click:x,y  wheel:x,y,n (n>0 away from the user)  type:text  key:Name  sleep:ms  shot:file.ppm
#include <X11/Xlib.h>
#include <X11/Xutil.h>
#include <X11/keysym.h>
#include <X11/XKBlib.h>
#include <X11/extensions/XTest.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
static Display *d;
static void wait_ms(int ms) { XSync(d, False); usleep(ms * 1000); }
static void key(KeySym s) {
    KeyCode c = XKeysymToKeycode(d, s);
    int shift = XkbKeycodeToKeysym(d, c, 0, 0) != s;
    if (shift) XTestFakeKeyEvent(d, XKeysymToKeycode(d, XK_Shift_L), True, 0);
    XTestFakeKeyEvent(d, c, True, 0); wait_ms(30); XTestFakeKeyEvent(d, c, False, 0);
    if (shift) XTestFakeKeyEvent(d, XKeysymToKeycode(d, XK_Shift_L), False, 0);
    wait_ms(40);
}
static void move(int x, int y) { XTestFakeMotionEvent(d, -1, x, y, 0); wait_ms(150); }
static void press(int b) { XTestFakeButtonEvent(d, b, True, 0); wait_ms(60); XTestFakeButtonEvent(d, b, False, 0); wait_ms(100); }
static void shot(const char *path) {
    XWindowAttributes a; Window root = DefaultRootWindow(d); XGetWindowAttributes(d, root, &a);
    XImage *i = XGetImage(d, root, 0, 0, a.width, a.height, AllPlanes, ZPixmap);
    FILE *f = fopen(path, "wb"); fprintf(f, "P6\n%d %d\n255\n", a.width, a.height);
    for (int y = 0; y < a.height; y++) for (int x = 0; x < a.width; x++) { unsigned long p = XGetPixel(i, x, y); fputc(p >> 16 & 255, f); fputc(p >> 8 & 255, f); fputc(p & 255, f); }
    fclose(f); XDestroyImage(i);
}
int main(int argc, char **argv) {
    d = XOpenDisplay(NULL); if (!d) return 1;
    for (int n = 1; n < argc; n++) {
        char *c = argv[n]; int x, y, k;
        if (sscanf(c, "click:%d,%d", &x, &y) == 2) { move(x, y); press(1); wait_ms(500); }
        else if (sscanf(c, "wheel:%d,%d,%d", &x, &y, &k) == 3) { move(x, y); for (int j = 0; j < abs(k); j++) press(k > 0 ? 4 : 5); wait_ms(500); }
        else if (!strncmp(c, "type:", 5)) { for (char *p = c + 5; *p; p++) key((KeySym)(unsigned char)*p); wait_ms(500); }
        else if (!strncmp(c, "key:", 4)) { key(XStringToKeysym(c + 4)); wait_ms(400); }
        else if (sscanf(c, "sleep:%d", &k) == 1) wait_ms(k);
        else if (!strncmp(c, "shot:", 5)) shot(c + 5);
    }
    XCloseDisplay(d); return 0;
}
