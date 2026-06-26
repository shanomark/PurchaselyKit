import Foundation

public struct PurchaselyReceiptValidationConfiguration: Equatable, Sendable {
    public let sharedSecret: String
    public let environment: PurchaselyReceiptValidationEnvironment
    public let excludeOldTransactions: Bool

    public init(
        sharedSecret: String,
        environment: PurchaselyReceiptValidationEnvironment = .production,
        excludeOldTransactions: Bool = true
    ) {
        self.sharedSecret = sharedSecret
        self.environment = environment
        self.excludeOldTransactions = excludeOldTransactions
    }
}

public enum PurchaselyReceiptValidationEnvironment: Equatable, Sendable {
    case production
    case sandbox
    case automatic

    var primaryEndpoint: URL {
        switch self {
        case .production, .automatic:
            return Self.productionEndpoint
        case .sandbox:
            return Self.sandboxEndpoint
        }
    }

    var allowsEnvironmentRetry: Bool {
        self == .automatic
    }

    static let productionEndpoint = URL(string: "https://buy.itunes.apple.com/verifyReceipt")!
    static let sandboxEndpoint = URL(string: "https://sandbox.itunes.apple.com/verifyReceipt")!
}

public struct PurchaselyReceiptValidationResult: Equatable, Sendable {
    public let status: Int
    public let environment: String?
    public let bundleId: String?
    public let appVersion: String?
    public let originalApplicationVersion: String?
    public let latestReceipt: String?
    public let inAppPurchases: [PurchaselyReceiptPurchase]
    public let latestReceiptInfo: [PurchaselyReceiptPurchase]
    public let pendingRenewalInfo: [[String: String]]

    public var isValid: Bool {
        status == 0
    }
}

public struct PurchaselyReceiptPurchase: Equatable, Sendable {
    public let productId: String
    public let transactionId: String
    public let originalTransactionId: String?
    public let purchaseDate: Date?
    public let expiresDate: Date?
    public let cancellationDate: Date?
    public let isTrialPeriod: Bool
    public let isInIntroOfferPeriod: Bool

    public var isActive: Bool {
        guard cancellationDate == nil else { return false }

        if let expiresDate {
            return expiresDate > Date()
        }

        return true
    }
}

struct PurchaselyReceiptValidator {
    private let session: URLSession
    private let receiptProvider: PurchaselyReceiptProviding

    init(
        session: URLSession = .shared,
        receiptProvider: PurchaselyReceiptProviding = BundleReceiptProvider()
    ) {
        self.session = session
        self.receiptProvider = receiptProvider
    }

    func validate(
        configuration: PurchaselyReceiptValidationConfiguration
    ) async throws -> PurchaselyReceiptValidationResult {
        let receiptData = try receiptProvider.receiptData()
        let receipt = receiptData.base64EncodedString()

        let firstResult = try await validate(
            receipt: receipt,
            configuration: configuration,
            endpoint: configuration.environment.primaryEndpoint
        )

        guard configuration.environment.allowsEnvironmentRetry else {
            return firstResult
        }

        if firstResult.status == 21007 {
            return try await validate(
                receipt: receipt,
                configuration: configuration,
                endpoint: PurchaselyReceiptValidationEnvironment.sandboxEndpoint
            )
        }

        if firstResult.status == 21008 {
            return try await validate(
                receipt: receipt,
                configuration: configuration,
                endpoint: PurchaselyReceiptValidationEnvironment.productionEndpoint
            )
        }

        return firstResult
    }

    private func validate(
        receipt: String,
        configuration: PurchaselyReceiptValidationConfiguration,
        endpoint: URL
    ) async throws -> PurchaselyReceiptValidationResult {
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: [
            "receipt-data": receipt,
            "password": configuration.sharedSecret,
            "exclude-old-transactions": configuration.excludeOldTransactions
        ])

        let (data, response) = try await session.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse,
              200..<300 ~= httpResponse.statusCode else {
            throw PurchaselyError.receiptValidationNetworkFailure
        }

        let payload = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        guard let payload else {
            throw PurchaselyError.receiptValidationInvalidResponse
        }

        return try PurchaselyReceiptValidationResult(payload: payload)
    }
}

protocol PurchaselyReceiptProviding {
    func receiptData() throws -> Data
}

struct BundleReceiptProvider: PurchaselyReceiptProviding {
    func receiptData() throws -> Data {
        guard let receiptURL = Bundle.main.appStoreReceiptURL,
              FileManager.default.fileExists(atPath: receiptURL.path) else {
            throw PurchaselyError.receiptNotFound
        }

        return try Data(contentsOf: receiptURL)
    }
}

extension PurchaselyReceiptValidationResult {
    init(payload: [String: Any]) throws {
        guard let status = payload["status"] as? Int else {
            throw PurchaselyError.receiptValidationInvalidResponse
        }

        let receipt = payload["receipt"] as? [String: Any]

        self.status = status
        self.environment = payload["environment"] as? String
        self.bundleId = receipt?["bundle_id"] as? String
        self.appVersion = receipt?["application_version"] as? String
        self.originalApplicationVersion = receipt?["original_application_version"] as? String
        self.latestReceipt = payload["latest_receipt"] as? String
        self.inAppPurchases = ((receipt?["in_app"] as? [[String: Any]]) ?? [])
            .compactMap(PurchaselyReceiptPurchase.init(payload:))
        self.latestReceiptInfo = ((payload["latest_receipt_info"] as? [[String: Any]]) ?? [])
            .compactMap(PurchaselyReceiptPurchase.init(payload:))
        self.pendingRenewalInfo = (payload["pending_renewal_info"] as? [[String: Any]])?
            .map { dictionary in
                dictionary.compactMapValues { $0 as? String }
            } ?? []
    }
}

extension PurchaselyReceiptPurchase {
    init?(payload: [String: Any]) {
        guard let productId = payload["product_id"] as? String,
              let transactionId = payload["transaction_id"] as? String else {
            return nil
        }

        self.productId = productId
        self.transactionId = transactionId
        self.originalTransactionId = payload["original_transaction_id"] as? String
        self.purchaseDate = Self.date(milliseconds: payload["purchase_date_ms"] as? String)
        self.expiresDate = Self.date(milliseconds: payload["expires_date_ms"] as? String)
        self.cancellationDate = Self.date(milliseconds: payload["cancellation_date_ms"] as? String)
        self.isTrialPeriod = (payload["is_trial_period"] as? String) == "true"
        self.isInIntroOfferPeriod = (payload["is_in_intro_offer_period"] as? String) == "true"
    }

    private static func date(milliseconds: String?) -> Date? {
        guard let milliseconds,
              let value = TimeInterval(milliseconds) else {
            return nil
        }

        return Date(timeIntervalSince1970: value / 1_000)
    }
}
