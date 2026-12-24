
import Foundation

public protocol _AccessibilityNotifications {}

extension _AccessibilityNotifications {
    public func post() {}
}

public enum AccessibilityNotification {
    public struct Announcement: _AccessibilityNotifications {
        public let value: String
        public init(_ value: String) {
            self.value = value
        }
    }
    public struct ScreenChanged: _AccessibilityNotifications {
        public let argument: Any?
        public init(_ argument: Any?) {
            self.argument = argument
        }
    }
}

extension Foundation.AttributeScopes {
    public struct AccessibilityAttributes: AttributeScope {
        public enum HeadingLevelAttribute: AttributedStringKey {
            public enum HeadingLevel: Int, Hashable, Sendable {
                case unspecified = 0
                case h1 = 1
                case h2 = 2
                case h3 = 3
                case h4 = 4
                case h5 = 5
                case h6 = 6
            }
            public typealias Value = HeadingLevel
            public static var name: String { "NSAccessibilityHeadingLevel" }
        }
    }
}
