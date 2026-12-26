/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

// androidx.compose.foundation.Image.

/// Compose's `Image(painter, contentDescription, modifier, alignment, contentScale, alpha, colorFilter)`.
/// Sized from the painter's intrinsic size unless the modifier constrains it; content outside the
/// bounds (ContentScale.crop) is clipped.
public func Image(painter: Painter, contentDescription: String?, modifier: Modifier = .empty,
                  alignment: Alignment = .center, contentScale: ContentScale = .fit, alpha: CGFloat = 1,
                  colorFilter: ColorFilter? = nil,
                  file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    var m = modifier
    if let contentDescription {
        m = m.semantics(file: file, line: line, column: column) { $0.contentDescription = contentDescription; $0.role = .image }
    }
    m = m.clipToBounds().paint(painter, alignment: alignment, contentScale: contentScale, alpha: alpha, colorFilter: colorFilter)
    Layout(m, file: file, line: line, column: column, content: {}) { _, constraints in
        layout(constraints.minW, constraints.minH) { _ in }
    }
}

/// Compose's `Image(bitmap: ImageBitmap, ...)`.
public func Image(bitmap: ImageBitmap, contentDescription: String?, modifier: Modifier = .empty,
                  alignment: Alignment = .center, contentScale: ContentScale = .fit, alpha: CGFloat = 1,
                  colorFilter: ColorFilter? = nil, filterQuality: FilterQuality = .low,
                  file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    let painter = remember(bitmap, filterQuality, file: file, line: line, column: column) {
        BitmapPainter(bitmap, filterQuality: filterQuality)
    }
    Image(painter: painter, contentDescription: contentDescription, modifier: modifier, alignment: alignment,
          contentScale: contentScale, alpha: alpha, colorFilter: colorFilter, file: file, line: line, column: column)
}

#if canImport(UIKit)
/// iOS convenience: `Image(uiImage:)` (Compose would use `painterResource`).
public func Image(uiImage: UIImage, contentDescription: String?, modifier: Modifier = .empty,
                  alignment: Alignment = .center, contentScale: ContentScale = .fit, alpha: CGFloat = 1,
                  colorFilter: ColorFilter? = nil, filterQuality: FilterQuality = .low,
                  file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    let bitmap = remember(ObjectIdentifier(uiImage), file: file, line: line, column: column) { uiImage.asImageBitmap() }
    Image(bitmap: bitmap, contentDescription: contentDescription, modifier: modifier, alignment: alignment,
          contentScale: contentScale, alpha: alpha, colorFilter: colorFilter, filterQuality: filterQuality,
          file: file, line: line, column: column)
}

/// Compose's `painterResource(id)` for asset-catalog names (and SF Symbols via `systemName`).
public func painterResource(_ name: String, bundle: Bundle = .main,
                            file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> Painter {
    // Reading LocalColorScheme makes the painter reload when the appearance changes (asset-catalog
    // light/dark variants), like Android re-resolving resources on a configuration change.
    let dark = LocalColorScheme.current.isDark
    let contrast = LocalAccessibilityManager.current.isDarkerSystemColorsEnabled      // a local, so that a change runs this again
    return remember(name, bundle.bundlePath, dark, contrast, file: file, line: line, column: column) {
        let traits = UITraitCollection {
            $0.userInterfaceStyle = dark ? .dark : .light
            $0.accessibilityContrast = contrast ? .high : .normal
            $0.displayScale = UIScreen.main.scale
        }
        if let ui = UIImage(named: name, in: bundle, compatibleWith: traits) { return BitmapPainter(ui.asImageBitmap()) as Painter }
        NSLog("painterResource: no image named %@ in %@", name, bundle.bundlePath)
        return ColorPainter(.clear)
    }
}
#endif
#endif
