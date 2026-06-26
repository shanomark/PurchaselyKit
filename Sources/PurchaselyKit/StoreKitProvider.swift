import StoreKit

protocol StoreKitProviding {
    var transactionUpdates: Transaction.Transactions { get }
    var currentEntitlements: Transaction.Transactions { get }

    func products(for identifiers: Set<String>) async throws -> [Product]
    func purchase(_ product: Product) async throws -> Product.PurchaseResult
    func sync() async throws
}

struct StoreKitProvider: StoreKitProviding {
    var transactionUpdates: Transaction.Transactions {
        Transaction.updates
    }

    var currentEntitlements: Transaction.Transactions {
        Transaction.currentEntitlements
    }

    func products(for identifiers: Set<String>) async throws -> [Product] {
        try await Product.products(for: identifiers)
    }

    func purchase(_ product: Product) async throws -> Product.PurchaseResult {
        try await product.purchase()
    }

    func sync() async throws {
        try await AppStore.sync()
    }
}
