/*
 * Copyright 2020 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 *
 * Modified for SwiftMultiplatform: translated to Swift with Foundation's Locale.
 */
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

public extension String {
    func toUpperCase(_ locale: Locale) -> String {
        #if os(Android) || os(Linux)
        // Without Foundation's locale data only the dotted i of Turkish and Azeri is told apart.
        return (dotsI(locale) ? replacingOccurrences(of: "i", with: "\u{130}") : self).uppercased()
        #else
        return uppercased(with: locale)
        #endif
    }
    func toLowerCase(_ locale: Locale) -> String {
        #if os(Android) || os(Linux)
        guard dotsI(locale) else { return lowercased() }
        return replacingOccurrences(of: "I\u{307}", with: "i").replacingOccurrences(of: "I", with: "\u{131}")
            .replacingOccurrences(of: "\u{130}", with: "i").lowercased()
        #else
        return lowercased(with: locale)
        #endif
    }
    /// The first character in title case, the rest as it is.
    func capitalize(_ locale: Locale) -> String {
        guard let first = unicodeScalars.first, first.properties.isLowercase else { return self }
        var title = first.properties.titlecaseMapping
        #if os(Android) || os(Linux)
        if first == "i" && dotsI(locale) { title = "\u{130}" }
        #else
        if first == "i" { title = "i".uppercased(with: locale) }
        #endif
        return title + String(unicodeScalars.dropFirst())
    }
    func decapitalize(_ locale: Locale) -> String {
        guard let first = first, first.isUppercase else { return self }
        return String(first).toLowerCase(locale) + dropFirst()
    }
    #if os(Android) || os(Linux)
    private func dotsI(_ locale: Locale) -> Bool { ["tr", "az"].contains(String(locale.identifier.prefix { $0 != "-" && $0 != "_" })) }
    #endif
}

public extension AnnotatedString {
    func toUpperCase(_ locale: Locale) -> AnnotatedString { transform { s, _ in s.toUpperCase(locale) } }
    func toLowerCase(_ locale: Locale) -> AnnotatedString { transform { s, _ in s.toLowerCase(locale) } }
    func capitalize(_ locale: Locale) -> AnnotatedString { transform { s, start in start == 0 ? s.capitalize(locale) : s } }
    func decapitalize(_ locale: Locale) -> AnnotatedString { transform { s, start in start == 0 ? s.decapitalize(locale) : s } }

    /// Each piece between two range edges on its own, so that the ranges still fit when a length changes.
    private func transform(_ change: (String, Int) -> String) -> AnnotatedString {
        let ns = NSString(string: text)
        var edges: Set<Int> = [0, ns.length]
        func collect<T>(_ ranges: [Range<T>]) { for r in ranges { edges.insert(max(0, min(r.start, ns.length))); edges.insert(max(0, min(r.end, ns.length))) } }
        collect(spanStyles); collect(paragraphStyles); collect(stringAnnotations); collect(linkAnnotations); collect(placeholders)
        collect(bulletAnnotations); collect(ttsAnnotations)
        let sorted = edges.sorted()
        var out = "", offsets: [Int: Int] = [0: 0]
        for (a, b) in zip(sorted, sorted.dropFirst()) {
            out += change(ns.substring(with: NSRange(location: a, length: b - a)), a)
            offsets[b] = out.utf16.count
        }
        func move<T>(_ ranges: [Range<T>]) -> [Range<T>] {
            ranges.map { Range($0.item, start: offsets[$0.start] ?? $0.start, end: offsets[$0.end] ?? $0.end, tag: $0.tag) }
        }
        var new = AnnotatedString(out, spanStyles: move(spanStyles), paragraphStyles: move(paragraphStyles),
                                  stringAnnotations: move(stringAnnotations), linkAnnotations: move(linkAnnotations),
                                  bulletAnnotations: move(bulletAnnotations), ttsAnnotations: move(ttsAnnotations))
        new.placeholders = move(placeholders)
        new.annotationOrder = annotationOrder
        return new
    }
}
#endif
