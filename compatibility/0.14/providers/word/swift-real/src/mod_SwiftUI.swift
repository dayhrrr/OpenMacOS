
import Foundation
public protocol View {
    associatedtype Body: View
    var body: Body { get }
}
extension Never: View {
    public var body: Never { fatalError() }
}
public struct EmptyView: View {
    public init() {}
    public var body: Never { fatalError() }
}
public struct Binding<Value> {
    public init() {}
}
public protocol ShapeStyle {}
public protocol ToolbarContent {
    associatedtype Body: ToolbarContent
    var body: Body { get }
}
public protocol ViewModifier {
    associatedtype Body: View
    associatedtype Content: View
}
public struct EnvironmentValues {
    public init() {}
}
public struct UnitPoint: Sendable { public init() {} }
public struct Angle: Sendable { public init() {} }
public struct Gradient: Sendable { public init() {} }
public struct KeyEquivalent: Sendable {
    public var character: Character
    public init(_ character: Character) { self.character = character }
}
public struct Transaction { public init() {} }
public struct Animation: Sendable { public init() {} }
public struct ToolbarItemPlacement: Sendable { public init() {} }
