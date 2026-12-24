
import Foundation
import CoreGraphics
import CoreTransferable
import UniformTypeIdentifiers
import Combine

@inline(never)
public func _omwZero<T>() -> T {
    let sz = max(MemoryLayout<T>.size, 1)
    let al = max(MemoryLayout<T>.alignment, 1)
    let p = UnsafeMutableRawPointer.allocate(byteCount: sz, alignment: al)
    p.initializeMemory(as: UInt8.self, repeating: 0, count: sz)
    let v = p.load(as: T.self)
    p.deallocate()
    return v
}

/* Types defined directly in SwiftUI_real (real metadata + accessors!) */
public struct Spring: Sendable {
    public var duration: Double
    public var bounce: Double
    public init(duration: Double = 0.5, bounce: Double = 0.0) { self.duration = duration; self.bounce = bounce }
}
public struct UnitCurve: Sendable {
    public init() {}
    public static var linear: UnitCurve { UnitCurve() }
}
public struct ContainerBackgroundPlacement: Sendable { public init() {} }
public struct ScrollDismissesKeyboardMode: Sendable {
    public init() {}
    public static var immediately: ScrollDismissesKeyboardMode { ScrollDismissesKeyboardMode() }
    public static var never: ScrollDismissesKeyboardMode { ScrollDismissesKeyboardMode() }
}
public struct Glass: Sendable {
    public init() {}
    public static var regular: Glass { Glass() }
    public func interactive(_ isEnabled: Bool = true) -> Glass { self }
    public func tint(_ color: Color?) -> Glass { self }
}
public struct TabSearchActivation: Sendable {
    public init() {}
    public static var searchTabSelection: TabSearchActivation { TabSearchActivation() }
}
extension Never: TabContent {
    public typealias TabValue = Never
}
public struct TabContentBuilder<TabValue: Hashable> {
    public struct Content<C: TabContent>: TabContent, View where C.TabValue == TabValue {
        public typealias TabValue = C.TabValue
        public typealias Body = Never
        public var body: Never { fatalError() }
    }
}


public protocol Keyframes<Value> {
    associatedtype Value
    associatedtype Body: Keyframes = Self
}
public protocol KeyframeTrackContent<Value> {
    associatedtype Value
    associatedtype Body: KeyframeTrackContent = Self
}
public struct KeyframesBuilder<Value> {}
public struct KeyframeTrackContentBuilder<Value> {}
public struct WidgetBundleBuilder {}

/* 1. Keyframe types & builders */
public struct MoveKeyframe<Value>: KeyframeTrackContent {
    public var to: Value
    public init(_ to: Value) { self.to = to }
}
public struct LinearKeyframe<Value>: KeyframeTrackContent {
    public var to: Value
    public var duration: Double
    public var timingCurve: UnitCurve
    public init(_ to: Value, duration: Double, timingCurve: UnitCurve = .linear) {
        self.to = to; self.duration = duration; self.timingCurve = timingCurve
    }
}
public struct CubicKeyframe<Value>: KeyframeTrackContent {
    public var to: Value
    public var duration: Double
    public var startVelocity: Value?
    public var endVelocity: Value?
    public init(_ to: Value, duration: Double, startVelocity: Value? = nil, endVelocity: Value? = nil) {
        self.to = to; self.duration = duration; self.startVelocity = startVelocity; self.endVelocity = endVelocity
    }
}
public struct SpringKeyframe<Value>: KeyframeTrackContent {
    public var to: Value
    public var duration: Double?
    public var spring: Spring
    public var startVelocity: Value?
    public init(_ to: Value, duration: Double? = nil, spring: Spring = Spring(duration: 0.5, bounce: 0.0), startVelocity: Value? = nil) {
        self.to = to; self.duration = duration; self.spring = spring; self.startVelocity = startVelocity
    }
}
public struct KeyframeTrack<Root, Value, Content: KeyframeTrackContent>: Keyframes {
    public typealias Value = Root
    public init(_ keyPath: WritableKeyPath<Root, Value>, content: () -> Content) {}
}
public struct _EmptyKeyframeTrackContent<Value>: KeyframeTrackContent { public init() {} }
public struct _TupleKeyframeTrackContent<Value, First, Second>: KeyframeTrackContent {
    public let first: First; public let second: Second
    public init(_ first: First, _ second: Second) { self.first = first; self.second = second }
}
public struct _TupleKeyframes<Value, First, Second>: Keyframes {
    public let first: First; public let second: Second
    public init(_ first: First, _ second: Second) { self.first = first; self.second = second }
}
extension KeyframesBuilder {
    public static func buildExpression<K: Keyframes>(_ expression: K) -> K where Value == K.Value { expression }
    public static func buildFinalResult<K: Keyframes>(_ component: K) -> K where Value == K.Value { component }
    public static func buildPartialBlock<K: Keyframes>(first: K) -> K where Value == K.Value { first }
    public static func buildPartialBlock<K1: Keyframes, K2: Keyframes>(accumulated: K1, next: K2) -> some Keyframes where Value == K1.Value, K1.Value == K2.Value {
        _TupleKeyframes<Value, K1, K2>(accumulated, next)
    }
}
extension KeyframeTrackContentBuilder {
    public struct Conditional<V, First: KeyframeTrackContent, Second: KeyframeTrackContent>: KeyframeTrackContent {
        public typealias Value = V
        public enum Storage { case first(First); case second(Second) }
        public let storage: Storage
        public init(_ storage: Storage) { self.storage = storage }
    }
    public static func buildBlock() -> some KeyframeTrackContent { _EmptyKeyframeTrackContent<Value>() }
    public static func buildExpression<K: KeyframeTrackContent>(_ expression: K) -> K where Value == K.Value { expression }
    public static func buildPartialBlock<K: KeyframeTrackContent>(first: K) -> K where Value == K.Value { first }
    public static func buildPartialBlock<K1: KeyframeTrackContent, K2: KeyframeTrackContent>(accumulated: K1, next: K2) -> some KeyframeTrackContent where Value == K1.Value, K1.Value == K2.Value {
        _TupleKeyframeTrackContent<Value, K1, K2>(accumulated, next)
    }
    public static func buildEither<K1: KeyframeTrackContent, K2: KeyframeTrackContent>(first: K1) -> Conditional<Value, K1, K2> where Value == K1.Value, K1.Value == K2.Value {
        Conditional(.first(first))
    }
    public static func buildEither<K1: KeyframeTrackContent, K2: KeyframeTrackContent>(second: K2) -> Conditional<Value, K1, K2> where Value == K1.Value, K1.Value == K2.Value {
        Conditional(.second(second))
    }
}

/* 2. Views, Layout, Navigation, Gradients, Share */
public struct GridLayout {}
public struct OnMoveTraitKey {}
public struct _TransformEffect: ViewModifier {
    public typealias Body = EmptyView; public typealias Content = EmptyView; public init() {}
}
public struct _SaturationEffect {}
public struct _TransactionModifier: ViewModifier {
    public typealias Body = EmptyView; public typealias Content = EmptyView; public init() {}
}
public struct _GeometryActionModifier<T> {
    public init(value: @escaping (GeometryProxy) -> T, action: @escaping (T) -> Void) {}
}
public struct EquatableView<Content: View>: View {
    public var content: Content; public var body: Content { content }
}
public struct NavigationView<Content: View>: View {
    public var content: Content
    public init(content: () -> Content) { self.content = content() }
    public var body: Content { content }
}
public struct NavigationLink<Label: View, Destination: View>: View {
    public var destination: Destination; public var label: Label
    public init(destination: Destination, label: () -> Label) { self.destination = destination; self.label = label() }
    public var body: Label { label }
}
extension NavigationLink where Destination == Never {
    public init<P: Decodable & Encodable & Hashable>(value: P?, label: () -> Label) { self = _omwZero() }
}
public struct Grid<Content: View>: View { public var body: Never { fatalError() } }
public struct GridRow<Content: View>: View { public var body: Never { fatalError() } }
public struct AngularGradient: ShapeStyle {
    public var gradient: Gradient; public var center: UnitPoint; public var startAngle: Angle; public var endAngle: Angle
    public init(gradient: Gradient, center: UnitPoint, startAngle: Angle, endAngle: Angle) {
        self.gradient = gradient; self.center = center; self.startAngle = startAngle; self.endAngle = endAngle
    }
    public init(gradient: Gradient, center: UnitPoint, angle: Angle) {
        self.gradient = gradient; self.center = center; self.startAngle = angle; self.endAngle = angle
    }
}
public struct SharePreview<Image, Icon> {}
extension SharePreview where Icon == Never {
    public init<S: StringProtocol>(_ title: S, image: Image) {}
}
public struct DefaultShareLinkLabel: View { public var body: Never { fatalError() }; public init() {} }
public struct ShareLink<Data, PreviewImage, PreviewIcon, Label: View>: View {
    public var body: Never { fatalError() }
    public init<T: Transferable>(item: T, subject: Text? = nil, message: Text? = nil, preview: SharePreview<PreviewImage, PreviewIcon>, label: () -> Label) where Data == CollectionOfOne<T> {}
}
extension ShareLink where Label == DefaultShareLinkLabel {
    public init<T: Transferable>(item: T, subject: Text? = nil, message: Text? = nil, preview: SharePreview<PreviewImage, PreviewIcon>) where Data == CollectionOfOne<T> {}
}

/* 3. ToolbarContent & Builders */
public struct TupleToolbarContent<T>: ToolbarContent {
    public var value: T; public init(_ value: T) { self.value = value }; public var body: Never { fatalError() }
}
public struct LimitedAvailabilityToolbarContent: ToolbarContent {
    public init<T: ToolbarContent>(erasing content: T) {}
    public var body: Never { fatalError() }
}
extension Optional: ToolbarContent where Wrapped: ToolbarContent { public var body: Never { fatalError() } }
extension _ConditionalContent: ToolbarContent where TrueContent: ToolbarContent, FalseContent: ToolbarContent { public var body: Never { fatalError() } }
extension ToolbarContentBuilder {
    public static func buildBlock<C: ToolbarContent>(_ content: C) -> some ToolbarContent { content }
    public static func buildEither<F: ToolbarContent, S: ToolbarContent>(first: F) -> _ConditionalContent<F, S> { _omwZero() }
    public static func buildEither<F: ToolbarContent, S: ToolbarContent>(second: S) -> _ConditionalContent<F, S> { _omwZero() }
    public static func buildIf<C: ToolbarContent>(_ content: C?) -> C? { content }
}
extension ToolbarItem where ID == () {
    public init(placement: ToolbarItemPlacement = _omwZero(), content: () -> Content) { self = _omwZero() }
}
extension ToolbarContent {
    public func sharedBackgroundVisibility(_ visibility: Visibility) -> some ToolbarContent { self }
}

/* 4. KeyEquivalent, KeyPress, Animation, KeyboardShortcut */
extension KeyEquivalent {
    public static var upArrow: KeyEquivalent { KeyEquivalent("\u{F700}") }
    public static var downArrow: KeyEquivalent { KeyEquivalent("\u{F701}") }
}
extension KeyPress {
    public struct Phases: OptionSet, SetAlgebra, Sendable {
        public let rawValue: Int
        public init(rawValue: Int) { self.rawValue = rawValue }
        public static var down: Phases { Phases(rawValue: 1) }
        public static var `repeat`: Phases { Phases(rawValue: 2) }
    }
    public var modifiers: EventModifiers { EventModifiers(rawValue: 0) }
}
extension Animation {
    public static func interpolatingSpring(mass: Double = 1.0, stiffness: Double, damping: Double, initialVelocity: Double = 0.0) -> Animation { _omwZero() }
    public static func spring(_ spring: Spring, blendDuration: Double = 0.0) -> Animation { _omwZero() }
}
extension KeyboardShortcut: Swift.Equatable {
    public static func == (lhs: KeyboardShortcut, rhs: KeyboardShortcut) -> Bool { true }
}

/* 5. Glass, Tab, NavigationSplitView, Menu, TabView */
public struct DefaultGlassEffectShape: Shape {
    public init() {}; public var body: Never { fatalError() }
}
public struct GlassEffectContainer<Content: View>: View {
    public init(spacing: CGFloat? = nil, content: () -> Content) {}
    public var body: Never { fatalError() }
}
public struct Tab<Value, Content, Label> {}
extension Tab: TabContent where Value: Hashable, Content: View, Label: View {
    public typealias TabValue = Value
    public var body: Never { fatalError() }
    public init(value: Value, content: () -> Content, label: () -> Label) {}
    public init(value: Value, role: TabRole?, content: () -> Content) where Label == DefaultTabLabel {}
}
extension _ConditionalContent: TabContent where TrueContent: TabContent, FalseContent: TabContent, TrueContent.TabValue == FalseContent.TabValue {
    public typealias TabValue = TrueContent.TabValue
    public var body: Never { fatalError() }
    public init(storage: Storage) { self = _omwZero() }
}
extension ForEach where Data.Element: Identifiable, ID == Data.Element.ID, Content: TabContent {
    public init<V>(_ data: Data, content: @escaping (Data.Element) -> Content) where V == Content.TabValue { self = _omwZero() }
}
extension TabView {
    public init<C: TabContent>(selection: Binding<SelectionValue>, content: () -> C) where Content == TabContentBuilder<SelectionValue>.Content<C> { self = _omwZero() }
}
extension NavigationSplitView {
    public init(sidebar: () -> Sidebar, detail: () -> Detail) where Content == EmptyView { self = _omwZero() }
}

/* 6. AppStorage, ProgressView, Styles, EnvironmentObject, Menu, TextField, GroupBox, Anchor, Image, MutableCollection */
extension Combine.ObservableObject {
    public static var environmentStore: WritableKeyPath<EnvironmentValues, Self?> { fatalError() }
}
extension AppStorage {
    public init(wrappedValue: Value, _ key: String, store: NSUserDefaults? = nil) where Value: RawRepresentable, Value.RawValue == String { self = _omwZero() }
}
extension ProgressView {
    public init(timerInterval: ClosedRange<Date>, countsDown: Bool = true, label: () -> Label, currentValueLabel: () -> CurrentValueLabel) { self = _omwZero() }
}
extension BorderedListStyle {
    public init(alternatesRowBackgrounds: Bool) { self.init() }
}
extension SwitchToggleStyle {
    public init(tint: Color) { self.init() }
}
extension EnvironmentObject {
    public func error() -> Never { fatalError("Missing EnvironmentObject") }
}
extension Menu {
    public init<S: StringProtocol>(_ title: S, content: () -> Content) where Label == Text { self = _omwZero() }
}
extension TextField where Label == Text {
    public init(_ titleKey: LocalizedStringKey, text: Binding<String>, onEditingChanged: @escaping (Bool) -> Void = { _ in }, onCommit: @escaping () -> Void = {}) { self = _omwZero() }
    public init<S: StringProtocol>(_ title: S, text: Binding<String>, onEditingChanged: @escaping (Bool) -> Void = { _ in }, onCommit: @escaping () -> Void = {}) { self = _omwZero() }
    public init(_ titleKey: LocalizedStringKey, text: Binding<String>, axis: Axis) { self = _omwZero() }
    public init(_ titleKey: LocalizedStringKey, text: Binding<String>, prompt: Text?) { self = _omwZero() }
    public init<V>(_ titleKey: LocalizedStringKey, value: Binding<V>, formatter: NSFormatter, onEditingChanged: @escaping (Bool) -> Void = { _ in }, onCommit: @escaping () -> Void = {}) { self = _omwZero() }
}
extension GroupBox where Label == EmptyView {
    public init(content: () -> Content) { self = _omwZero() }
}
extension Image: CoreTransferable.Transferable {
    public typealias Representation = CoreTransferable._EmptyTransferRepresentation
    public static var transferRepresentation: CoreTransferable._EmptyTransferRepresentation {
        CoreTransferable._EmptyTransferRepresentation()
    }
}
extension Anchor.Source where Value == CGRect {
    public static var bounds: Anchor<CGRect>.Source { _omwZero() }
}
extension Swift.MutableCollection {
    public mutating func move(fromOffsets source: IndexSet, toOffset destination: Int) {}
}

/* 7. ModifiedContent & View Modifiers */
extension ModifiedContent where Modifier == AccessibilityAttachmentModifier {
    public func accessibilityAction(named name: Text, _ handler: @escaping () -> Void) -> ModifiedContent<Content, AccessibilityAttachmentModifier> { self }
    public func accessibilityAction<S: StringProtocol>(named name: S, _ handler: @escaping () -> Void) -> ModifiedContent<Content, AccessibilityAttachmentModifier> { self }
    public func accessibilitySortPriority(_ value: Double) -> ModifiedContent<Content, AccessibilityAttachmentModifier> { self }
    public func accessibilityRespondsToUserInteraction(_ respondsToUserInteraction: Bool = true) -> ModifiedContent<Content, AccessibilityAttachmentModifier> { self }
}

extension View {
    public func imageScale(_ scale: Image.Scale) -> some View { self }
    public func onKeyPress(keys: Set<KeyEquivalent>, phases: KeyPress.Phases = [.down, .repeat], action: @escaping (KeyPress) -> KeyPress.Result) -> some View { self }
    public func onKeyPress(_ key: KeyEquivalent, phases: KeyPress.Phases = [.down, .repeat], action: @escaping (KeyPress) -> KeyPress.Result) -> some View { self }
    public func contextMenu<I: Hashable, M: View>(forSelectionType itemType: I.Type = I.self, menu: @escaping (Set<I>) -> M, primaryAction: ((Set<I>) -> Void)? = nil) -> some View { self }
    public func refreshable(action: @escaping @Sendable () async -> Void) -> some View { self }
    public func fileImporter(isPresented: Binding<Bool>, allowedContentTypes: [UTType], onCompletion: @escaping (Result<URL, Error>) -> Void) -> some View { self }
    public func fileImporter(isPresented: Binding<Bool>, allowedContentTypes: [UTType], allowsMultipleSelection: Bool, onCompletion: @escaping (Result<[URL], Error>) -> Void) -> some View { self }
    public func colorMultiply(_ color: Color) -> some View { self }
    public func compositingGroup() -> some View { self }
    public func keyframeAnimator<V, E: Equatable, C: View, K: Keyframes>(initialValue: V, trigger: E, content: @escaping @Sendable (PlaceholderContentView<Self>, V) -> C, keyframes: @escaping (V) -> K) -> some View where V == K.Value { self }
    public func privacySensitive(_ sensitive: Bool = true) -> some View { self }
    public func accessibilityAction(named name: Text, _ handler: @escaping () -> Void) -> ModifiedContent<Self, AccessibilityAttachmentModifier> {
        ModifiedContent(content: self, modifier: AccessibilityAttachmentModifier())
    }
    public func containerBackground<V: View>(for container: ContainerBackgroundPlacement, alignment: Alignment = _omwZero(), content: () -> V) -> some View { self }
    public func accessibilitySortPriority(_ value: Double) -> ModifiedContent<Self, AccessibilityAttachmentModifier> {
        ModifiedContent(content: self, modifier: AccessibilityAttachmentModifier())
    }
    public func task<T: Equatable>(id value: T, priority: TaskPriority = .userInitiated, _ action: @escaping @Sendable () async -> Void) -> some View { self }
    public func task(priority: TaskPriority = .userInitiated, _ action: @escaping @Sendable () async -> Void) -> some View { self }
    public func tabViewSearchActivation(_ activation: TabSearchActivation) -> some View { self }
    public func searchable(text: Binding<String>, placement: SearchFieldPlacement = _omwZero(), prompt: Text? = nil) -> some View { self }
    public func glassEffect<S: Shape>(_ glass: Glass = .regular, in shape: S) -> some View { self }
    public func onScrollVisibilityChange(threshold: Double = 0.5, _ action: @escaping (Bool) -> Void) -> some View { self }
}

/* 8. AnimatableModifier & Widget protocols */
public protocol AnimatableModifier: ViewModifier, Animatable {}
extension AnimatableModifier {
    public static func _makeView(modifier: _GraphValue<Self>, inputs: _ViewInputs, body: @escaping (_Graph, _ViewInputs) -> _ViewOutputs) -> _ViewOutputs { _omwZero() }
    public static func _makeViewList(modifier: _GraphValue<Self>, inputs: _ViewListInputs, body: @escaping (_Graph, _ViewListInputs) -> _ViewListOutputs) -> _ViewListOutputs { _omwZero() }
}
public protocol WidgetConfiguration {}
public protocol Widget {
    associatedtype Body: WidgetConfiguration
    var body: Body { get }
    init()
}
public protocol WidgetBundle {
    associatedtype Body: Widget
    var body: Body { get }
    init()
}
extension WidgetBundleBuilder {
    public static func buildBlock<W: Widget>(_ content: W) -> some Widget { content }
}
