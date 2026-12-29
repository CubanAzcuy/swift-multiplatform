#!/usr/bin/env python3
# Copyright 2026 The Android Open Source Project
# SPDX-License-Identifier: Apache-2.0
"""Uses the installed Lab app on an Android device as a person would, through adb: real touches, keys, the keyboard and Back.

    drive.py -s SERIAL [CASE...]      all cases without names; exit status 1 if one fails

It reads the screen with uiautomator, so it also checks what accessibility services are told. The device must be unlocked.
It touches nothing while another app is in front, and closes the Lab app at the end. SharedAppTests/DriveTests.swift is the same for Linux.
"""
import argparse, re, subprocess, sys, time, xml.etree.ElementTree as ET

APP = "dev.swiftmultiplatform.lab.android"

class Failed(Exception): pass

class Device:
    def __init__(self, serial): self.serial = serial
    def shell(self, *words): return subprocess.run(["adb", "-s", self.serial, "shell", *words], capture_output=True, text=True, timeout=60).stdout
    def front(self): return f"{APP}/" in "".join(l for l in self.shell("dumpsys", "window").splitlines() if "mCurrentFocus" in l)
    def input(self, *words):
        if not self.front(): raise Failed("the Lab app is not in front")
        self.shell("input", *map(str, words)); time.sleep(0.6)
    def start(self):
        self.shell("am", "force-stop", APP)
        self.shell("am", "start", "-W", "-n", f"{APP}/dev.swiftmultiplatform.ComposeActivity"); self.until(lambda: self.front(), "the app starts")
    def nodes(self):
        for _ in range(4):
            self.shell("uiautomator", "dump", "/data/local/tmp/drive.xml")
            text = self.shell("cat", "/data/local/tmp/drive.xml")
            try: root = ET.fromstring(text[text.index("<"):])
            except (ValueError, ET.ParseError): time.sleep(0.5); continue
            out = []
            for n in root.iter("node"):
                b = list(map(int, re.findall(r"-?\d+", n.get("bounds", "")))) or [0] * 4
                out.append((n.get("text") or n.get("content-desc") or "", b, n))
            return out
        raise Failed("uiautomator reads no screen")
    def until(self, ok, what, seconds=15):
        end = time.time() + seconds
        while time.time() < end:
            if ok(): return
            time.sleep(0.4)
        raise Failed(what)
    def find(self, text, part=False): return next((b for t, b, _ in self.nodes() if (text in t if part else t == text) and b[2] > b[0] and b[3] > b[1]), None)
    def sees(self, text, seconds=15): self.until(lambda: self.find(text, part=True), f"no \"{text}\" on the screen", seconds)
    def gone(self, text): self.until(lambda: not self.find(text, part=True), f"\"{text}\" is still on the screen")
    def tap(self, text):
        self.until(lambda: self.find(text), f"nothing to tap reads \"{text}\"")
        b = self.find(text); self.input("tap", (b[0] + b[2]) // 2, (b[1] + b[3]) // 2)
    def swipe(self, x0, y0, x1, y1, ms=400): self.input("swipe", int(x0), int(y0), int(x1), int(y1), ms)
    def size(self): return list(map(int, re.findall(r"(\d+)x(\d+)", self.shell("wm", "size"))[-1]))
    def page(self, title):
        """Opens a page from the app's list: beside the page in a wide window, behind the menu button in a narrow one."""
        self.start()
        self.until(lambda: self.nodes() and any(t for t, _, _ in self.nodes()), "the first page")
        if len([1 for t, _, _ in self.nodes() if t in ("Screen basics", "Huge Markdown", "Complex dashboard")]) < 2: self.tap("Open navigation menu")
        w, h = self.size()
        for _ in range(12):
            if self.find(title): break
            self.swipe(200, h * 0.75, 200, h * 0.3, 500)
        self.tap(title); time.sleep(0.8)

def field(d):
    d.page("Material text fields")
    d.sees("We never share it"); d.tap("Email"); d.input("text", "ada")
    d.sees("An email address has an @"); d.input("text", "@b.c"); d.sees("ada@b.c"); d.sees("We never share it")

def slider(d):
    d.page("Sliders")
    d.sees("Range: 20% to 70%")
    label = d.find("Range: 20% to 70%")
    thumbs = [b for t, b, n in d.nodes() if n.get("class") == "android.widget.SeekBar"]
    if not thumbs: raise Failed("no slider is told to accessibility services")
    b = min((b for b in thumbs if b[1] >= label[1]), key=lambda b: (b[1], b[0]))
    x, y = (b[0] + b[2]) // 2, (b[1] + b[3]) // 2
    d.swipe(x, y, x + (d.size()[0] - x) * 0.2, y, 600)
    d.gone("Range: 20% to")
    d.sees("to 70%")

def rail(d):
    d.page("Rails & drawers")
    d.sees("Labels: always"); d.tap("Change"); d.sees("Labels: when selected"); d.tap("Short bar"); d.gone("Labels:")

def back(d):
    d.page("Back gesture")
    d.tap("Open sheet"); d.sees("Swipe back: the sheet"); d.input("keyevent", "BACK"); d.gone("Swipe back: the sheet"); d.sees("Open sheet")

def scroll(d):
    d.page("LazyColumn stress")
    w, h = d.size(); texts = lambda: [t for t, b, _ in d.nodes() if t and b[0] > w * 0.35]
    first = texts()
    d.swipe(w * 0.7, h * 0.8, w * 0.7, h * 0.3, 500); time.sleep(1.5)
    if texts() == first: raise Failed("the list did not move")

CASES = dict(field=field, slider=slider, rail=rail, back=back, scroll=scroll)

def main():
    p = argparse.ArgumentParser(); p.add_argument("-s", required=True); p.add_argument("cases", nargs="*", choices=[*CASES, []])
    a = p.parse_args(); d = Device(a.s); bad = 0
    for name in a.cases or CASES:
        try: CASES[name](d); print("passed", name, flush=True)
        except (Failed, subprocess.TimeoutExpired) as e:
            bad += 1; print("FAILED", name, "-", e, flush=True)
            if isinstance(e, Failed) and "in front" in str(e): break
    d.shell("am", "force-stop", APP); d.shell("rm", "-f", "/data/local/tmp/drive.xml")
    return 1 if bad else 0

if __name__ == "__main__": sys.exit(main())
