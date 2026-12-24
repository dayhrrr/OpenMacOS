
public struct UTType: Hashable, Sendable {
    public let identifier: String
    public init(importedAs identifier: String, conformingTo parentType: UTType? = nil) {
        self.identifier = identifier
    }
}
