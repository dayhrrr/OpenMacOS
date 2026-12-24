
import Foundation
public protocol _IntentValue {
    associatedtype ValueType
    associatedtype UnwrappedType
}
public protocol AppEntity: _IntentValue {}
public struct IntentDialog: Sendable { public init() {} }
public enum InputConnectionBehavior: Sendable { case `default` }
public final class IntentParameter<Value: _IntentValue & Sendable> {
    public init() {}
}
