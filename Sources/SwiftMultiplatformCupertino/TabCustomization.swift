#if canImport(UIKit)
import Foundation
import SwiftMultiplatform

/// SwiftUI's `TabViewCustomization`: what the user moved and hid in a `.sidebarAdaptable` tab view on an iPad. Only tabs and sections
/// with a `customizationID` take part. It is `Codable`; keep it wherever the app keeps its settings.
public struct TabViewCustomization: Equatable, Codable, Sendable {
    /// The user's order, as customization IDs. What isn't named here (a tab the app got later) keeps its place after its neighbour.
    var barOrder: [String] = [], sectionOrder: [String] = [], tabOrder: [String: [String]] = [:]
    var bar: [String: Bool] = [:], sidebar: [String: Bool] = [:]

    public init() {}

    public struct TabCustomization {
        /// `.automatic` until the user or the app chose.
        public var sidebarVisibility: Visibility
        public internal(set) var tabBarVisibility: Visibility
    }
    public subscript(tab id: String) -> TabCustomization {
        get { TabCustomization(sidebarVisibility: Self.visibility(sidebar[id]), tabBarVisibility: Self.visibility(bar[id])) }
        set { sidebar[id] = newValue.sidebarVisibility == .automatic ? nil : newValue.sidebarVisibility == .visible }
    }

    public struct SectionCustomization {
        /// Nil while the section's tabs stand as declared.
        public internal(set) var tabOrder: [String]?
        public mutating func resetTabOrder() { tabOrder = nil }
    }
    public subscript(section id: String) -> SectionCustomization {
        get { SectionCustomization(tabOrder: tabOrder[id]) }
        set { tabOrder[id] = newValue.tabOrder }
    }

    public mutating func resetVisibility() { bar = [:]; sidebar = [:] }
    public mutating func resetSectionOrder() { sectionOrder = [] }

    private static func visibility(_ v: Bool?) -> Visibility { v.map { $0 ? .visible : .hidden } ?? .automatic }

    /// `declared` in the user's order. IDs the user never moved follow the neighbour they are declared after; `nil` can't be moved
    /// and keeps its index.
    static func sorted(_ declared: [String?], by order: [String]) -> [Int] {
        let known = Set(order), movable = declared.indices.filter { declared[$0] != nil }
        var out = order.compactMap { id in movable.first { declared[$0] == id } }
        for (k, i) in movable.enumerated() where !known.contains(declared[i]!) {
            let at = k == 0 ? 0 : (out.firstIndex(of: movable[k - 1]) ?? out.count - 1) + 1
            out.insert(i, at: at)
        }
        for i in declared.indices where declared[i] == nil { out.insert(i, at: min(i, out.count)) }
        return out
    }
}

/// SwiftUI's `TabCustomizationBehavior`: `.disabled` can neither be moved nor hidden, `.reorderable` only moved.
public enum TabCustomizationBehavior: Equatable, Sendable { case automatic, reorderable, disabled }
#endif
