
public struct Data: Sendable {
    public init() {}
}
public struct Date: Comparable, Sendable {
    public init() {}
    public static func < (lhs: Date, rhs: Date) -> Bool { false }
}
public struct URL: Sendable {
    public init() {}
}
public struct IndexSet: Sendable {
    public init() {}
}
public struct LocalizedStringResource: Sendable {
    public init() {}
}
public protocol AttributedStringKey {
    associatedtype Value: Hashable
    static var name: String { get }
}
public protocol AttributeScope {}
public enum AttributeScopes {}
public struct PresentationIntent: Sendable {
    public struct TableColumn: Sendable {
        public enum Alignment: Sendable {
            case left
            case center
            case right
        }
    }
}
public struct AttributedString: Sendable {
    public struct MarkdownSourcePosition: Sendable {
        public var startLine: Int = 0
        public var startColumn: Int = 0
        public var endLine: Int = 0
        public var endColumn: Int = 0
    }
}

extension NSURLResourceKey: Swift.Hashable {
    public func hash(into hasher: inout Hasher) {}
    public static func == (lhs: NSURLResourceKey, rhs: NSURLResourceKey) -> Bool { true }
}
