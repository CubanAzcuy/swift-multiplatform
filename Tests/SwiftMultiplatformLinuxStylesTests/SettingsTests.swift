/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
// Modified for SwiftMultiplatform: the desktop's settings from their text, and the looks made of them.
#if os(Linux)
import Glibc
import SwiftMultiplatform
import XCTest
@testable import SwiftMultiplatformLinuxStyles

final class SettingsTests: XCTestCase {
    /// GNOME takes the nearest of its nine accents for any other: its own stay as they are.
    func testAnyAccentBecomesOneOfGnomes() {
        for own: UInt32 in [0x3584e4, 0x2190a4, 0x3a944a, 0xc88800, 0xed5b00, 0xe62d42, 0xd56199, 0x9141ac, 0x6f8396] {
            XCTAssertEqual(LinuxLook.adwaitaAccent(LinuxRGB(own)), LinuxRGB(own), String(own, radix: 16))
        }
        XCTAssertEqual(LinuxLook.adwaitaAccent(LinuxRGB(0x3daee9)), LinuxRGB(0x3584e4), "KDE's blue")
        XCTAssertEqual(LinuxLook.adwaitaAccent(LinuxRGB(0x808080)), LinuxRGB(0x6f8396), "grey")
        var a = LinuxAppearance(); a.accent = LinuxRGB(0x3daee9)
        XCTAssertEqual(LinuxLook(a).accent, Color(0xff3584e4))
        a.style = .breeze
        XCTAssertEqual(LinuxLook(a).accent, Color(0xff3daee9))
    }
    func testDesktopNames() {
        XCTAssertEqual(LinuxStyle.forDesktop("KDE"), .breeze)
        XCTAssertEqual(LinuxStyle.forDesktop("ubuntu:GNOME"), .adwaita)
        XCTAssertEqual(LinuxStyle.forDesktop("COSMIC"), .cosmic)
        XCTAssertEqual(LinuxStyle.forDesktop("X-Cinnamon"), .mintY)
        XCTAssertEqual(LinuxStyle.forDesktop("XFCE"), .adwaita)
        XCTAssertEqual(LinuxStyle.forDesktop(""), .adwaita)
    }

    func testPortalReplies() {
        XCTAssertEqual(Parse.portalNumber("   variant       variant          uint32 1\n"), 1)
        XCTAssertEqual(Parse.portalColor("variant variant struct { double 1 double 0.5 double 0 }"), LinuxRGB(1, 0.5, 0))
        XCTAssertNil(Parse.portalColor("variant variant struct { double -1 double -1 double -1 }"))
        XCTAssertNil(Parse.portalNumber(""))
        // The same answers from gdbus, where a system has no dbus-send.
        XCTAssertEqual(Parse.portalNumber(LinuxPortal.plain("(<<uint32 1>>,)\n")), 1)
        XCTAssertEqual(Parse.portalNumber(LinuxPortal.plain("(<<1.25>>,)\n")), 1.25)
        XCTAssertEqual(Parse.portalColor(LinuxPortal.plain("(<<(1.0, 0.5, 0.0)>>,)\n")), LinuxRGB(1, 0.5, 0))
        XCTAssertNil(Parse.portalColor(LinuxPortal.plain("(<<(-1.0, -1.0, -1.0)>>,)\n")))
    }

    func testKdeglobals() {
        var a = LinuxAppearance(style: .breeze)
        Parse.kde("[General]\nAccentColor=255,0,0\n\n[Colors:Window]\nBackgroundNormal=32,35,38\nForegroundNormal=252,252,252\n", into: &a)
        XCTAssertEqual(a.dark, true)
        XCTAssertEqual(a.accent, LinuxRGB(1, 0, 0))
        XCTAssertEqual(a.window, LinuxRGB(32 / 255, 35 / 255, 38 / 255))
    }

    func testCosmicKeys() {
        var a = LinuxAppearance(style: .cosmic)
        let keys = [
            "background": "(base: \"#1B1B1BFF\", component: (base: \"#2E2E2EFF\", on: \"#000000FF\"), on: \"#DEDEDEFF\")",
            "accent": "(base: (red: 1.0, green: 0.5, blue: 0.0, alpha: 1.0), hover: \"#000000FF\")",
            "corner_radii": "(radius_0: (0.0, 0.0, 0.0, 0.0), radius_s: (2.0, 2.0, 2.0, 2.0), radius_xl: (4.0, 4.0, 4.0, 4.0))",
            "spacing": "(space_none: 0, space_s: 8, space_m: 12)",
            "frosted_windows": "true", "frosted": "Low", "alpha_map": "(low: 0.7, low_2: 0.6, medium: 0.5)",
        ]
        Parse.cosmic({ keys[$0] }, into: &a)
        XCTAssertEqual(a.window, LinuxRGB(0x1b1b1b))
        XCTAssertEqual(a.text, LinuxRGB(0xdedede))
        XCTAssertEqual(a.button, LinuxRGB(0x2e2e2e))
        XCTAssertEqual(a.accent, LinuxRGB(1, 0.5, 0))
        XCTAssertEqual(a.buttonRadius, 4)
        XCTAssertEqual(a.cardRadius, 2)
        XCTAssertEqual(a.spacingScale, 0.5)
        XCTAssertEqual(a.glassAlpha, 0.7)
    }

    func testGlassOnlyWithBlurBehind() {
        var a = LinuxAppearance(style: .cosmic)
        a.glassAlpha = 0.5
        XCTAssertEqual(LinuxLook(a).window.a, 1)
        XCTAssertEqual(LinuxLook(a, blurBehind: true).window.a, 0.5, accuracy: 0.01)
        XCTAssertEqual(LinuxLook(a, blurBehind: true).popover.a, 1)
    }

    func testAskedDarkDropsTheOtherModesColours() {
        var a = LinuxAppearance(style: .breeze)
        a.dark = true; a.window = LinuxRGB(0x000000)
        XCTAssertEqual(LinuxLook(a).window, LinuxLook.color(LinuxRGB(0x000000)))
        XCTAssertEqual(LinuxLook(a, dark: false).window, LinuxLook.color(LinuxRGB(0xeff0f1)))
    }

    func testFonts() {
        XCTAssertEqual(Parse.pangoFont("variant       variant          Adwaita Sans 11").0, "Adwaita Sans")
        XCTAssertEqual(Parse.pangoFont("'Ubuntu Medium 10'\n").0, "Ubuntu")
        XCTAssertEqual(Parse.pangoFont("'Ubuntu Medium 10'\n").1, 10)
        XCTAssertEqual(Parse.qtFont("Noto Sans,10,-1,5,400,0").0, "Noto Sans")
        XCTAssertEqual(Parse.qtFont("Noto Sans,10,-1,5,400,0").1, 10)
        XCTAssertEqual(Parse.families("DejaVu Sans\nNoto Looped Lao,Noto Looped Lao Bold\n"), ["DejaVu Sans", "Noto Looped Lao", "Noto Looped Lao Bold"])
        var a = LinuxAppearance(style: .breeze)
        a.fontPoints = 12
        XCTAssertEqual(LinuxLook(a).font, 16)
        XCTAssertEqual(Parse.mintAccent("'Mint-Y-Dark-Aqua'"), LinuxRGB(0x1f9ede))
        XCTAssertNil(Parse.mintAccent("'Mint-Y-Dark'"))
        XCTAssertNil(Parse.mintAccent("Adwaita"))
    }

    func testCosmicDensity() {
        var a = LinuxAppearance(style: .cosmic)
        XCTAssertEqual(LinuxLook(a).controlHeight, 32)
        a.spacingScale = 0.5
        XCTAssertEqual(LinuxLook(a).controlHeight, 28)
        a.spacingScale = 1.5
        XCTAssertEqual(LinuxLook(a).controlHeight, 36)
    }

    /// What the theme does once a second: a written kdeglobals changes the stamp, and reading again gives the new accent.
    func testAChangedFileIsSeen() throws {
        let dir = (getenv("TMPDIR").map { String(cString: $0) } ?? ".") + "/linux-styles-\(getpid())"
        mkdir(dir, 0o700)
        let before = getenv("XDG_CONFIG_HOME").map { String(cString: $0) }
        setenv("XDG_CONFIG_HOME", dir, 1)
        defer {
            unlink(dir + "/kdeglobals"); rmdir(dir)
            if let before { setenv("XDG_CONFIG_HOME", before, 1) } else { unsetenv("XDG_CONFIG_HOME") }
        }
        func write(_ text: String) throws {
            let f = try XCTUnwrap(fopen(dir + "/kdeglobals", "w"))
            fputs(text, f); fclose(f)
        }
        try write("[General]\nAccentColor=255,0,0\n")
        let first = DesktopSettings.stamp()
        XCTAssertEqual(DesktopSettings.read(.breeze).accent, LinuxRGB(1, 0, 0))
        usleep(20_000)
        try write("[General]\nAccentColor=0,255,0\n")
        XCTAssertNotEqual(DesktopSettings.stamp(), first)
        XCTAssertEqual(DesktopSettings.read(.breeze).accent, LinuxRGB(0, 1, 0))

        // COSMIC's files are read and stamped too.
        let folders = ["/cosmic", "/cosmic/com.system76.CosmicTheme.Mode", "/cosmic/com.system76.CosmicTheme.Mode/v1"]
        for p in folders { mkdir(dir + p, 0o700) }
        let mode = dir + "/cosmic/com.system76.CosmicTheme.Mode/v1/is_dark"
        defer { unlink(mode); for p in folders.reversed() { rmdir(dir + p) }; unlink(dir + "/kdeglobals"); rmdir(dir) }
        let without = DesktopSettings.stamp()
        let f = try XCTUnwrap(fopen(mode, "w")); fputs("false", f); fclose(f)
        XCTAssertNotEqual(DesktopSettings.stamp(), without)
        XCTAssertEqual(DesktopSettings.read(.cosmic).dark, false)
    }

    /// The settings watcher is a child process: it must not keep the app's locks, and stop() must end it.
    func testTheWatcherKeepsNoLockAndStops() throws {
        let path = (getenv("TMPDIR").map { String(cString: $0) } ?? ".") + "/linux-styles-lock-\(getpid())"
        let first = open(path, O_CREAT | O_RDWR, 0o600)
        defer { unlink(path) }
        XCTAssertEqual(flock(first, LOCK_EX | LOCK_NB), 0)
        let watcher = PortalMonitor("echo up; read line")
        usleep(100_000)
        XCTAssertTrue(watcher.changed(), "the child never ran")
        close(first)
        let second = open(path, O_RDWR)
        XCTAssertEqual(flock(second, LOCK_EX | LOCK_NB), 0, "the child still holds the lock")
        close(second)
        let start = time(nil)
        watcher.stop()
        XCTAssertLessThan(time(nil) - start, 5)
    }

    func testDates() {
        XCTAssertEqual(LinuxDate(1970, 1, 1).days, 0)
        XCTAssertEqual(LinuxDate(2026, 12, 23).weekday, 2)          // Wednesday
        XCTAssertEqual(LinuxDate(days: LinuxDate(2028, 2, 29).days), LinuxDate(2028, 2, 29))
        XCTAssertEqual(LinuxDate(2027, 1, 31).addingMonths(1), LinuxDate(2027, 2, 28))
        XCTAssertEqual(LinuxDate(2027, 1, 15).addingMonths(-1), LinuxDate(2026, 12, 15))
        XCTAssertEqual(LinuxDate("2026-02-03"), LinuxDate(2026, 2, 3))
        XCTAssertNil(LinuxDate("2026-02-30"))
        XCTAssertNil(LinuxDate("26-2-3"))
        XCTAssertEqual(LinuxTime("9:05"), LinuxTime(9, 5))
        XCTAssertEqual(LinuxTime("2359"), LinuxTime(23, 59))
        XCTAssertNil(LinuxTime("24:00"))
        XCTAssertNil(LinuxTime("9:5"))
    }
}
#endif
