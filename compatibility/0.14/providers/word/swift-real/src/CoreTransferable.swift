
import Foundation
import UniformTypeIdentifiers

public protocol TransferRepresentation {}

public protocol Transferable {
    associatedtype Representation: TransferRepresentation
    static var transferRepresentation: Representation { get }
}

public struct DataRepresentation<Item>: TransferRepresentation {
    public init(
        contentType: UTType,
        exporting: @escaping @Sendable (Item) async throws -> Data,
        importing: @escaping @Sendable (Data) async throws -> Item
    ) {}
}

public struct _EmptyTransferRepresentation: TransferRepresentation {
    public init() {}
}

extension Never: Transferable {
    public typealias Representation = _EmptyTransferRepresentation
    public static var transferRepresentation: _EmptyTransferRepresentation { _EmptyTransferRepresentation() }
}

extension Foundation.URL: Transferable {
    public typealias Representation = _EmptyTransferRepresentation
    public static var transferRepresentation: _EmptyTransferRepresentation { _EmptyTransferRepresentation() }
}

extension NSItemProvider {
    public func loadTransferable<T: Transferable>(
        type: T.Type,
        completionHandler: @escaping @Sendable (Result<T, Error>) -> Void
    ) -> NSProgress {
        return NSProgress()
    }

    public func register<T: Transferable>(_ item: @autoclosure @escaping @Sendable () -> T) {}
}
