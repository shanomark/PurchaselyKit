import XCTest
@testable import PurchaselyKit

final class PurchaselyReceiptValidationTests: XCTestCase {
    func testAutomaticEnvironmentUsesProductionFirstAndAllowsRetry() {
        let environment = PurchaselyReceiptValidationEnvironment.automatic

        XCTAssertEqual(
            environment.primaryEndpoint,
            PurchaselyReceiptValidationEnvironment.productionEndpoint
        )
        XCTAssertTrue(environment.allowsEnvironmentRetry)
    }

    func testSandboxEnvironmentUsesSandboxEndpointWithoutRetry() {
        let environment = PurchaselyReceiptValidationEnvironment.sandbox

        XCTAssertEqual(
            environment.primaryEndpoint,
            PurchaselyReceiptValidationEnvironment.sandboxEndpoint
        )
        XCTAssertFalse(environment.allowsEnvironmentRetry)
    }

    func testReceiptValidationResultParsesApplePayload() throws {
        let payload: [String: Any] = [
            "status": 0,
            "environment": "Sandbox",
            "latest_receipt": "base64",
            "receipt": [
                "bundle_id": "com.example.app",
                "application_version": "12",
                "original_application_version": "1",
                "in_app": [
                    [
                        "product_id": "premium_monthly",
                        "transaction_id": "1000001",
                        "original_transaction_id": "1000000",
                        "purchase_date_ms": "1700000000000",
                        "expires_date_ms": "4102444800000",
                        "is_trial_period": "true",
                        "is_in_intro_offer_period": "false"
                    ]
                ]
            ],
            "latest_receipt_info": [
                [
                    "product_id": "premium_monthly",
                    "transaction_id": "1000002",
                    "expires_date_ms": "4102444800000"
                ]
            ],
            "pending_renewal_info": [
                [
                    "product_id": "premium_monthly",
                    "auto_renew_status": "1"
                ]
            ]
        ]

        let result = try PurchaselyReceiptValidationResult(payload: payload)

        XCTAssertTrue(result.isValid)
        XCTAssertEqual(result.environment, "Sandbox")
        XCTAssertEqual(result.bundleId, "com.example.app")
        XCTAssertEqual(result.inAppPurchases.first?.productId, "premium_monthly")
        XCTAssertEqual(result.inAppPurchases.first?.transactionId, "1000001")
        XCTAssertEqual(result.inAppPurchases.first?.isTrialPeriod, true)
        XCTAssertEqual(result.latestReceiptInfo.first?.transactionId, "1000002")
        XCTAssertEqual(result.pendingRenewalInfo.first?["auto_renew_status"], "1")
    }
}
