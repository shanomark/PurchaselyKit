import Foundation
import StoreKit

public enum Purchasely {
    private static let lock = NSLock()
    private static var client = PurchaselyClient()

    public static func configure(
        productIds: Set<String>,
        entitlementMapping: [String: Set<String>] = [:],
        receiptValidation: PurchaselyReceiptValidationConfiguration? = nil,
        callbackQueue: DispatchQueue = .main
    ) {
        lock.lock()
        client.configure(
            productIds: productIds,
            entitlementMapping: entitlementMapping,
            receiptValidation: receiptValidation,
            callbackQueue: callbackQueue
        )
        lock.unlock()
    }

    public static func start() {
        lock.lock()
        let currentClient = client
        lock.unlock()
        currentClient.start()
    }

    public static func stop() {
        lock.lock()
        let currentClient = client
        lock.unlock()
        currentClient.stop()
    }

    public static func fetchProducts(
        completion: @escaping (Result<[PurchaselyProduct], PurchaselyError>) -> Void
    ) {
        lock.lock()
        let currentClient = client
        lock.unlock()
        currentClient.fetchProducts(completion: completion)
    }

    public static func purchase(
        productId: String,
        completion: @escaping (Result<PurchaselyPurchaseResult, PurchaselyError>) -> Void
    ) {
        lock.lock()
        let currentClient = client
        lock.unlock()
        currentClient.purchase(productId: productId, completion: completion)
    }

    public static func restorePurchases(
        completion: @escaping (Result<[PurchaselyEntitlement], PurchaselyError>) -> Void
    ) {
        lock.lock()
        let currentClient = client
        lock.unlock()
        currentClient.restorePurchases(completion: completion)
    }

    public static func validateReceipt(
        completion: @escaping (Result<PurchaselyReceiptValidationResult, PurchaselyError>) -> Void
    ) {
        lock.lock()
        let currentClient = client
        lock.unlock()
        currentClient.validateReceipt(completion: completion)
    }

    @discardableResult
    public static func observeEntitlements(
        _ observer: @escaping ([PurchaselyEntitlement]) -> Void
    ) -> PurchaselyObservationToken {
        lock.lock()
        let currentClient = client
        lock.unlock()
        return currentClient.observeEntitlements(observer)
    }
}
