# Contributing

Thank you for helping. This project is experimental, so please open an issue before a large change: the part you want to change may be about to move.

## The one rule: Compose is the reference

Most of this library is Jetpack Compose translated into Swift. Before you change something, look at Google's file first.

- Same folder, file name, names and behaviour as in [AndroidX](https://github.com/androidx/androidx/tree/androidx-main/compose). `foundation/lazy/LazyList.kt` is found under the same path here.
- Where Swift can't do what Kotlin does, take the closest form Swift developers know, and say why in the pull request.
- Android and Linux follow Google exactly. On iPhone, iPad, Mac and Apple TV, springs, bounces and timings were tuned beside Apple's own controls: don't change them without a measurement on a device.

## Set up

You need a Mac with the current Xcode. The [tools](https://github.com/CubanAzcuy/swift-multiplatform-tools) install the rest, for Android and Linux too.

## Test

| What | How |
|---|---|
| Runtime, macros, UI without a screen | `swift test -j 3` |
| UI on iPhone | the `SwiftMultiplatformLab` scheme in `MacTestApp`, on a simulator |
| Android and Linux | the app in `TestApp`, with the tools |

A fix needs a test that fails without it. If Compose has a test for the same thing, translate that one and keep its name. If it then fails, fix the code and not the test.

## Files

- A file translated from Google keeps its licence header, with a line "Modified for SwiftMultiplatform:" that says what changed. Never copy code whose license you don't know.
- Code for one platform goes in a file or folder for that platform, behind an interface all platforms share.
- No work per frame that isn't needed. If a change could cost speed, say what you measured, in a release build.
- Some places differ from Google's files only to be fast. [Speed](docs/multiplatform/PERFORMANCE.md) lists them: read it before you take over a file from a newer Compose.

## Checks

Before a pull request, run the lint and format checks that all our repositories share, and fix what they say. With
[swift-multiplatform-tools](https://github.com/CubanAzcuy/swift-multiplatform-tools) cloned beside this repository:

    ../swift-multiplatform-tools/lint/check.sh

## Pull requests

- One subject each, with a message that says what an app sees differently.
- Pictures or a short video for anything that shows on screen, before and after.
- Say what you did not test.
- If AI wrote a part, say so. You are responsible for it all the same.

By sending a change you agree that it is published under the [Apache License 2.0](LICENSE). Everybody here follows the [code of conduct](CODE_OF_CONDUCT.md).
