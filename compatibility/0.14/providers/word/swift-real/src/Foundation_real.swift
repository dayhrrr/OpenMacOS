
extension PresentationIntent.TableColumn.Alignment: Swift.RawRepresentable {
    public typealias RawValue = Int
    public init?(rawValue: Int) {
        switch rawValue {
        case 0: self = .left
        case 1: self = .center
        case 2: self = .right
        default: return nil
        }
    }
    public var rawValue: Int {
        switch self {
        case .left: return 0
        case .center: return 1
        case .right: return 2
        }
    }
}

extension Swift.Range where Bound == String.Index {
    public init?<S: StringProtocol>(_ position: AttributedString.MarkdownSourcePosition, in string: S) {
        return nil
    }
}

public struct _OMWBookmarkError: Error {}

extension URL {
    @_silgen_name("$s10Foundation3URLV12bookmarkData7options30includingResourceValuesForKeys10relativeToAA0D0VSo28NSURLBookmarkCreationOptionsV_ShySo16NSURLResourceKeyaGSgACSgtKF")
    public func bookmarkData(
        options: NSURLBookmarkCreationOptions = [],
        includingResourceValuesForKeys keys: Set<NSURLResourceKey>? = nil,
        relativeTo url: URL? = nil
    ) throws -> Data {
        return Data()
    }

    public init(
        resolvingBookmarkData data: borrowing Data,
        options: NSURLBookmarkResolutionOptions = [],
        relativeTo url: borrowing URL? = nil,
        bookmarkDataIsStale isStale: inout Bool
    ) throws {
        isStale = false
        throw _OMWBookmarkError()
    }
}
