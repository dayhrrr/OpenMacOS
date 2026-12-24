
import Foundation
import SwiftUI

public enum WidgetFamily: Int, Hashable, Sendable {
    case systemSmall = 0
    case systemMedium = 1
    case systemLarge = 2
    case systemExtraLarge = 3
    case accessoryCircular = 4
    case accessoryRectangular = 5
    case accessoryInline = 6
}

public struct WidgetRenderingMode: Equatable, Hashable, Sendable {
    public let rawValue: Int
    public init(rawValue: Int = 0) { self.rawValue = rawValue }
    public static var fullColor: WidgetRenderingMode { WidgetRenderingMode(rawValue: 0) }
    public static var accented: WidgetRenderingMode { WidgetRenderingMode(rawValue: 1) }
    public static var vibrant: WidgetRenderingMode { WidgetRenderingMode(rawValue: 2) }
    public static func == (lhs: WidgetRenderingMode, rhs: WidgetRenderingMode) -> Bool {
        lhs.rawValue == rhs.rawValue
    }
}

public struct WidgetAccentedRenderingMode: Equatable, Hashable, Sendable {
    public let rawValue: Int
    public init(rawValue: Int = 0) { self.rawValue = rawValue }
    public static var fullColor: WidgetAccentedRenderingMode { WidgetAccentedRenderingMode(rawValue: 0) }
    public static var desaturated: WidgetAccentedRenderingMode { WidgetAccentedRenderingMode(rawValue: 1) }
}

public struct TimelineEntryRelevance: Sendable {
    public var score: Float
    public var duration: Double
    public init(score: Float = 0, duration: Double = 0) { self.score = score; self.duration = duration }
}

public protocol TimelineEntry {
    var date: Date { get }
    var relevance: TimelineEntryRelevance? { get }
}

extension TimelineEntry {
    public var relevance: TimelineEntryRelevance? { nil }
}

public struct TimelineReloadPolicy: Sendable {
    public let kind: Int
    public init(kind: Int = 0) { self.kind = kind }
    public static var never: TimelineReloadPolicy { TimelineReloadPolicy(kind: 0) }
}

public struct Timeline<EntryType: TimelineEntry> {
    public let entries: [EntryType]
    public let policy: TimelineReloadPolicy
    public init(entries: [EntryType], policy: TimelineReloadPolicy) {
        self.entries = entries
        self.policy = policy
    }
}

public struct TimelineProviderContext {
    public var displaySize: CGSize { CGSize(width: 170, height: 170) }
    public var isPreview: Bool { false }
    public init() {}
}

public struct WidgetRelevance<Configuration> {
    public init() {}
}

public protocol TimelineProvider {
    associatedtype Entry: TimelineEntry
    func placeholder(in context: TimelineProviderContext) -> Entry
    func getSnapshot(in context: TimelineProviderContext, completion: @escaping (Entry) -> Void)
    func getTimeline(in context: TimelineProviderContext, completion: @escaping (Timeline<Entry>) -> Void)
    func relevance() async -> WidgetRelevance<Void>
}

extension TimelineProvider {
    public func relevance() async -> WidgetRelevance<Void> { WidgetRelevance<Void>() }
}

public struct StaticConfiguration<Content: View>: WidgetConfiguration {
    public init<Provider: TimelineProvider>(
        kind: String,
        provider: Provider,
        content: @escaping (Provider.Entry) -> Content
    ) {}
}

extension SwiftUI.WidgetBundle {
    public static func main() {}
}

extension SwiftUI.EnvironmentValues {
    public var widgetFamily: WidgetFamily { .systemMedium }
    public var widgetRenderingMode: WidgetRenderingMode {
        get { .fullColor }
        set {}
    }
}

extension SwiftUI.WidgetConfiguration {
    public func description<S: StringProtocol>(_ description: S) -> some WidgetConfiguration { self }
    public func supportedFamilies(_ families: [WidgetFamily]) -> some WidgetConfiguration { self }
    public func _contentMarginsDisabled() -> some WidgetConfiguration { self }
    public func configurationDisplayName<S: StringProtocol>(_ displayName: S) -> some WidgetConfiguration { self }
    public func _containerBackgroundRemovable(_ isRemovable: Bool) -> some WidgetConfiguration { self }
}

extension SwiftUI.ContainerBackgroundPlacement {
    public static var widget: ContainerBackgroundPlacement { ContainerBackgroundPlacement() }
}

extension SwiftUI.View {
    public func widgetAccentable(_ accentable: Bool = true) -> some View { self }
}

extension SwiftUI.Image {
    public func widgetAccentedRenderingMode(_ mode: WidgetAccentedRenderingMode?) -> some View { self }
}
