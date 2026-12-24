
import Foundation
import CoreGraphics
import CoreTransferable
import UniformTypeIdentifiers
import Combine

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
public struct Binding<Value> {}
public protocol ShapeStyle {}
public protocol Shape: View {}
public protocol Animatable {
    associatedtype AnimatableData
    var animatableData: AnimatableData { get set }
}
public protocol ToolbarContent {
    associatedtype Body: ToolbarContent
    var body: Body { get }
}
extension Never: ToolbarContent {}
public protocol ViewModifier {
    associatedtype Body: View
    associatedtype Content: View
}
public protocol TabContent {
    associatedtype TabValue: Hashable
    associatedtype Body: TabContent
    var body: Body { get }
}
public struct EnvironmentValues {}
public struct UnitPoint: Sendable {}
public struct Angle: Sendable {}
public struct Gradient: Sendable {}
public struct Color: Sendable, ShapeStyle {}
public struct Text: View {
    public var body: Never { fatalError() }
}
public struct LocalizedStringKey: Sendable {}
public enum Axis: Int8, Sendable { case horizontal, vertical }
public struct Image: View {
    public enum Scale: Sendable { case small, medium, large }
    public var body: Never { fatalError() }
}
public struct KeyEquivalent: Hashable, Sendable {
    public var character: Character
    public init(_ character: Character) { self.character = character }
}
public struct EventModifiers: OptionSet, Sendable {
    public let rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }
}
public struct KeyPress: Sendable {
    public enum Result: Sendable { case handled, ignored }
}
public struct KeyboardShortcut: Sendable {}
public struct Transaction {}
public struct Animation: Sendable {}
public struct ToolbarItemPlacement: Sendable {}
public struct ToolbarItem<ID, Content: View>: ToolbarContent {
    public var body: Never { fatalError() }
}
public struct Alignment: Sendable {}
public enum Visibility: Sendable { case automatic, visible, hidden }
public struct SearchFieldPlacement: Sendable {}
public struct GeometryProxy {}
public struct AccessibilityAttachmentModifier: ViewModifier {
    public typealias Body = EmptyView
    public typealias Content = EmptyView
    public init() {}
}
public struct ModifiedContent<Content, Modifier> {
    public var content: Content
    public var modifier: Modifier
    public init(content: Content, modifier: Modifier) {
        self.content = content
        self.modifier = modifier
    }
}
public struct _ConditionalContent<TrueContent, FalseContent> {
    public enum Storage {
        case trueContent(TrueContent)
        case falseContent(FalseContent)
    }
    public let storage: Storage
}
public struct AppStorage<Value> {}
public struct ProgressView<Label: View, CurrentValueLabel: View>: View {
    public var body: Never { fatalError() }
}
public struct BorderedListStyle { public init() {} }
public struct SwitchToggleStyle { public init() {} }
public struct EnvironmentObject<ObjectType: ObservableObject> {}
public struct Menu<Label: View, Content: View>: View {
    public var body: Never { fatalError() }
}
public struct TextField<Label: View>: View {
    public var body: Never { fatalError() }
}
public struct GroupBox<Label: View, Content: View>: View {
    public var body: Never { fatalError() }
}
public struct PlaceholderContentView<Value>: View {
    public var body: Never { fatalError() }
}
public struct Anchor<Value> {
    public struct Source {}
}
public struct NavigationSplitView<Sidebar: View, Content: View, Detail: View>: View {
    public var body: Never { fatalError() }
}
public struct TabRole: Sendable {}
public struct DefaultTabLabel: View {
    public var body: Never { fatalError() }
}
public struct ForEach<Data: RandomAccessCollection, ID: Hashable, Content> {}
public struct TabView<SelectionValue: Hashable, Content: View>: View {
    public var body: Never { fatalError() }
}
public struct _Graph {}
public struct _GraphValue<Value> {}
public struct _ViewInputs {}
public struct _ViewOutputs {}
public struct _ViewListInputs {}
public struct _ViewListOutputs {}
public class NSHostingView<Content: View> {}
public struct ToolbarContentBuilder {}
