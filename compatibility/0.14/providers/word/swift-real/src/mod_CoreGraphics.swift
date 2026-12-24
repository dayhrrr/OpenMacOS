@frozen public struct CGFloat: Sendable {
    public var native: Double
    public init(_ value: Double = 0.0) { self.native = value }
}
