import Foundation
import StoreKit

public struct PurchaselyProduct: Equatable, Sendable, Comparable {
    public let id: String
    public let displayName: String
    public let description: String
    public let displayPrice: String
    public let type: PurchaselyProductType

    init(product: Product) {
        self.id = product.id
        self.displayName = product.displayName
        self.description = product.description
        self.displayPrice = product.displayPrice
        self.type = PurchaselyProductType(productType: product.type)
    }

    public static func < (lhs: PurchaselyProduct, rhs: PurchaselyProduct) -> Bool {
        lhs.id < rhs.id
    }
}

public enum PurchaselyProductType: String, Sendable {
    case consumable
    case nonConsumable
    case nonRenewable
    case autoRenewable
    case unknown

    init(productType: Product.ProductType) {
        switch productType {
        case .consumable:
            self = .consumable
        case .nonConsumable:
            self = .nonConsumable
        case .nonRenewable:
            self = .nonRenewable
        case .autoRenewable:
            self = .autoRenewable
        default:
            self = .unknown
        }
    }
}

public struct PurchaselyEntitlement: Equatable, Sendable, Comparable {
    public let id: String
    public let productId: String
    public let expirationDate: Date?
    public let isActive: Bool

    public static func < (lhs: PurchaselyEntitlement, rhs: PurchaselyEntitlement) -> Bool {
        if lhs.id == rhs.id {
            return lhs.productId < rhs.productId
        }

        return lhs.id < rhs.id
    }
}

public struct PurchaselyPurchaseResult: Equatable, Sendable {
    public let productId: String
    public let transactionId: String
    public let entitlements: [PurchaselyEntitlement]
}

public enum PurchaselyError: Error, Equatable, Sendable {
    case notConfigured
    case receiptValidationNotConfigured
    case receiptNotFound
    case receiptValidationNetworkFailure
    case receiptValidationInvalidResponse
    case productNotFound(String)
    case userCancelled
    case pending
    case verificationFailed(Error)
    case storeKit(Error)
    case unknownPurchaseResult

    public static func == (lhs: PurchaselyError, rhs: PurchaselyError) -> Bool {
        switch (lhs, rhs) {
        case (.notConfigured, .notConfigured),
             (.receiptValidationNotConfigured, .receiptValidationNotConfigured),
             (.receiptNotFound, .receiptNotFound),
             (.receiptValidationNetworkFailure, .receiptValidationNetworkFailure),
             (.receiptValidationInvalidResponse, .receiptValidationInvalidResponse),
             (.userCancelled, .userCancelled),
             (.pending, .pending),
             (.unknownPurchaseResult, .unknownPurchaseResult):
            return true
        case let (.productNotFound(lhsId), .productNotFound(rhsId)):
            return lhsId == rhsId
        case (.verificationFailed, .verificationFailed),
             (.storeKit, .storeKit):
            return true
        default:
            return false
        }
    }
}
