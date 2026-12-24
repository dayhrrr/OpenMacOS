
public struct Transaction: Sendable {
    public struct OfferType: RawRepresentable, Hashable, Sendable {
        public let rawValue: Int
        public init(rawValue: Int) { self.rawValue = rawValue }
    }
    public enum RefundRequestStatus: Hashable, Sendable {
        case userCancelled
        case success
    }
    public enum RefundRequestError: Error, Hashable, Sendable {
        case duplicateRequest
        case failed
    }
}
public struct Product: Sendable {
    public struct SubscriptionInfo: Sendable {
        public struct RenewalInfo: Sendable {}
    }
}
