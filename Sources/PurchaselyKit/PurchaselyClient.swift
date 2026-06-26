import Foundation
import StoreKit

final class PurchaselyClient {
    private let queue = DispatchQueue(label: "com.purchaselykit.client", attributes: .concurrent)
    private let storeKit: StoreKitProviding
    private let receiptValidator: PurchaselyReceiptValidator
    private let observerStore = PurchaselyObserverStore()

    private var configuredProductIds = Set<String>()
    private var entitlementMapping = [String: Set<String>]()
    private var receiptValidationConfiguration: PurchaselyReceiptValidationConfiguration?
    private var callbackQueue = DispatchQueue.main
    private var cachedProducts = [String: Product]()
    private var transactionUpdatesTask: Task<Void, Never>?

    init(
        storeKit: StoreKitProviding = StoreKitProvider(),
        receiptValidator: PurchaselyReceiptValidator = PurchaselyReceiptValidator()
    ) {
        self.storeKit = storeKit
        self.receiptValidator = receiptValidator
    }

    func configure(
        productIds: Set<String>,
        entitlementMapping: [String: Set<String>],
        receiptValidation: PurchaselyReceiptValidationConfiguration?,
        callbackQueue: DispatchQueue
    ) {
        queue.sync(flags: .barrier) {
            self.configuredProductIds = productIds
            self.entitlementMapping = entitlementMapping
            self.receiptValidationConfiguration = receiptValidation
            self.callbackQueue = callbackQueue
            self.cachedProducts.removeAll()
        }
    }

    func start() {
        queue.sync(flags: .barrier) {
            guard self.transactionUpdatesTask == nil else { return }

            self.transactionUpdatesTask = Task { [weak self] in
                guard let self else { return }

                for await verificationResult in self.storeKit.transactionUpdates {
                    guard !Task.isCancelled else { return }
                    await self.handleTransactionUpdate(verificationResult)
                }
            }
        }
    }

    func stop() {
        queue.sync(flags: .barrier) {
            self.transactionUpdatesTask?.cancel()
            self.transactionUpdatesTask = nil
        }
    }

    func fetchProducts(
        completion: @escaping (Result<[PurchaselyProduct], PurchaselyError>) -> Void
    ) {
        Task {
            do {
                let ids = configuredProductIdsSnapshot()
                guard !ids.isEmpty else {
                    complete(.failure(.notConfigured), completion: completion)
                    return
                }

                let products = try await storeKit.products(for: ids)
                setCachedProducts(products)
                complete(.success(products.map(PurchaselyProduct.init(product:)).sorted()), completion: completion)
            } catch {
                complete(.failure(.storeKit(error)), completion: completion)
            }
        }
    }

    func purchase(
        productId: String,
        completion: @escaping (Result<PurchaselyPurchaseResult, PurchaselyError>) -> Void
    ) {
        Task {
            do {
                let product = try await productForPurchase(productId: productId)
                let result = try await storeKit.purchase(product)

                switch result {
                case .success(let verificationResult):
                    let transaction = try verifiedTransaction(from: verificationResult)
                    let entitlements = await currentEntitlements()
                    await transaction.finish()
                    notifyEntitlementObservers(entitlements)
                    complete(.success(PurchaselyPurchaseResult(
                        productId: transaction.productID,
                        transactionId: String(transaction.id),
                        entitlements: entitlements
                    )), completion: completion)
                case .userCancelled:
                    complete(.failure(.userCancelled), completion: completion)
                case .pending:
                    complete(.failure(.pending), completion: completion)
                @unknown default:
                    complete(.failure(.unknownPurchaseResult), completion: completion)
                }
            } catch let error as PurchaselyError {
                complete(.failure(error), completion: completion)
            } catch {
                complete(.failure(.storeKit(error)), completion: completion)
            }
        }
    }

    func restorePurchases(
        completion: @escaping (Result<[PurchaselyEntitlement], PurchaselyError>) -> Void
    ) {
        Task {
            do {
                try await storeKit.sync()
                let entitlements = await currentEntitlements()
                notifyEntitlementObservers(entitlements)
                complete(.success(entitlements), completion: completion)
            } catch {
                complete(.failure(.storeKit(error)), completion: completion)
            }
        }
    }

    func validateReceipt(
        completion: @escaping (Result<PurchaselyReceiptValidationResult, PurchaselyError>) -> Void
    ) {
        Task {
            guard let configuration = receiptValidationConfigurationSnapshot() else {
                complete(.failure(.receiptValidationNotConfigured), completion: completion)
                return
            }

            do {
                let result = try await receiptValidator.validate(configuration: configuration)
                complete(.success(result), completion: completion)
            } catch let error as PurchaselyError {
                complete(.failure(error), completion: completion)
            } catch {
                complete(.failure(.storeKit(error)), completion: completion)
            }
        }
    }

    @discardableResult
    func observeEntitlements(
        _ observer: @escaping ([PurchaselyEntitlement]) -> Void
    ) -> PurchaselyObservationToken {
        let token = observerStore.add(observer)

        Task {
            let entitlements = await currentEntitlements()
            callbackQueueSnapshot().async {
                observer(entitlements)
            }
        }

        return token
    }

    private func handleTransactionUpdate(_ verificationResult: VerificationResult<Transaction>) async {
        do {
            let transaction = try verifiedTransaction(from: verificationResult)
            let entitlements = await currentEntitlements()
            await transaction.finish()
            notifyEntitlementObservers(entitlements)
        } catch {
            return
        }
    }

    private func currentEntitlements() async -> [PurchaselyEntitlement] {
        var entitlements = [PurchaselyEntitlement]()

        for await verificationResult in storeKit.currentEntitlements {
            guard let transaction = try? verifiedTransaction(from: verificationResult) else {
                continue
            }

            entitlements.append(contentsOf: makeEntitlements(from: transaction))
        }

        return entitlements.sorted()
    }

    private func makeEntitlements(from transaction: Transaction) -> [PurchaselyEntitlement] {
        let entitlementIds = entitlementIdsSnapshot(for: transaction.productID)

        if entitlementIds.isEmpty {
            return [
                PurchaselyEntitlement(
                    id: transaction.productID,
                    productId: transaction.productID,
                    expirationDate: transaction.expirationDate,
                    isActive: isActive(transaction)
                )
            ]
        }

        return entitlementIds.map {
            PurchaselyEntitlement(
                id: $0,
                productId: transaction.productID,
                expirationDate: transaction.expirationDate,
                isActive: isActive(transaction)
            )
        }
    }

    private func isActive(_ transaction: Transaction) -> Bool {
        guard transaction.revocationDate == nil else { return false }

        if let expirationDate = transaction.expirationDate {
            return expirationDate > Date()
        }

        return true
    }

    private func productForPurchase(productId: String) async throws -> Product {
        if let product = cachedProductSnapshot(productId: productId) {
            return product
        }

        let products = try await storeKit.products(for: [productId])
        setCachedProducts(products)

        guard let product = products.first(where: { $0.id == productId }) else {
            throw PurchaselyError.productNotFound(productId)
        }

        return product
    }

    private func verifiedTransaction(
        from result: VerificationResult<Transaction>
    ) throws -> Transaction {
        switch result {
        case .verified(let transaction):
            return transaction
        case .unverified(_, let error):
            throw PurchaselyError.verificationFailed(error)
        }
    }

    private func notifyEntitlementObservers(_ entitlements: [PurchaselyEntitlement]) {
        observerStore.notify(entitlements, callbackQueue: callbackQueueSnapshot())
    }

    private func complete<Value>(
        _ result: Result<Value, PurchaselyError>,
        completion: @escaping (Result<Value, PurchaselyError>) -> Void
    ) {
        callbackQueueSnapshot().async {
            completion(result)
        }
    }

    private func configuredProductIdsSnapshot() -> Set<String> {
        queue.sync { configuredProductIds }
    }

    private func entitlementIdsSnapshot(for productId: String) -> Set<String> {
        queue.sync { entitlementMapping[productId] ?? [] }
    }

    private func callbackQueueSnapshot() -> DispatchQueue {
        queue.sync { callbackQueue }
    }

    private func receiptValidationConfigurationSnapshot() -> PurchaselyReceiptValidationConfiguration? {
        queue.sync { receiptValidationConfiguration }
    }

    private func cachedProductSnapshot(productId: String) -> Product? {
        queue.sync { cachedProducts[productId] }
    }

    private func setCachedProducts(_ products: [Product]) {
        queue.sync(flags: .barrier) {
            for product in products {
                self.cachedProducts[product.id] = product
            }
        }
    }
}
