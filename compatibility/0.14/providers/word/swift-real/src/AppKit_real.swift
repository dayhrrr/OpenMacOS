
import Foundation

extension Foundation.AttributeScopes {
    public var appKit: AppKitAttributes.Type { AppKitAttributes.self }

    public struct AppKitAttributes: AttributeScope {
        public enum FontAttribute: AttributedStringKey {
            public typealias Value = Int
            public static var name: String { "NSFont" }
        }
        public enum ForegroundColorAttribute: AttributedStringKey {
            public typealias Value = Int
            public static var name: String { "NSColor" }
        }
        public enum ParagraphStyleAttribute: AttributedStringKey {
            public typealias Value = Int
            public static var name: String { "NSParagraphStyle" }
        }
        public enum UnderlineStyleAttribute: AttributedStringKey {
            public typealias Value = Int
            public static var name: String { "NSUnderline" }
        }
        public enum UnderlineColorAttribute: AttributedStringKey {
            public typealias Value = Int
            public static var name: String { "NSUnderlineColor" }
        }
        public enum CursorAttribute: AttributedStringKey {
            public typealias Value = Int
            public static var name: String { "NSCursor" }
        }

        public var font: FontAttribute { fatalError() }
        public var foregroundColor: ForegroundColorAttribute { fatalError() }
        public var paragraphStyle: ParagraphStyleAttribute { fatalError() }
        public var underlineStyle: UnderlineStyleAttribute { fatalError() }
        public var underlineColor: UnderlineColorAttribute { fatalError() }
        public var cursor: CursorAttribute { fatalError() }
    }
}
