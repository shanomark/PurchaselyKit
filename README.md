# PurchaselyKit

PurchaselyKit is a StoreKit 2 wrapper for iOS 15.6+ with Swift block-based APIs.

## Installation

### Swift Package Manager

Add this repository in Xcode:

```swift
.package(url: "https://github.com/shanomark/PurchaselyKit.git", from: "0.1.1")
```

### CocoaPods

```ruby
pod "PurchaselyKit", "~> 0.1.1"
```

## Quick Start

```swift
import PurchaselyKit

Purchasely.configure(
    productIds: [
        "premium_monthly",
        "premium_yearly",
        "lifetime"
    ],
    entitlementMapping: [
        "premium_monthly": ["premium"],
        "premium_yearly": ["premium"],
        "lifetime": ["premium"]
    ],
    receiptValidation: PurchaselyReceiptValidationConfiguration(
        sharedSecret: "app_shared_secret",
        environment: .automatic
    )
)

Purchasely.start()

Purchasely.fetchProducts { result in
    switch result {
    case .success(let products):
        print(products)
    case .failure(let error):
        print(error)
    }
}

Purchasely.purchase(productId: "premium_monthly") { result in
    switch result {
    case .success(let purchase):
        print(purchase.entitlements)
    case .failure(let error):
        print(error)
    }
}

let token = Purchasely.observeEntitlements { entitlements in
    print(entitlements)
}

token.cancel()
```

## Receipt Validation

PurchaselyKit can validate the local App Store receipt from the app by calling
Apple's `verifyReceipt` endpoint.

```swift
Purchasely.configure(
    productIds: ["premium_monthly"],
    entitlementMapping: [
        "premium_monthly": ["premium"]
    ],
    receiptValidation: PurchaselyReceiptValidationConfiguration(
        sharedSecret: "app_shared_secret",
        environment: .automatic
    )
)

Purchasely.validateReceipt { result in
    switch result {
    case .success(let receipt):
        guard receipt.isValid else {
            return
        }

        let activeSubscriptions = receipt.latestReceiptInfo.filter {
            $0.isActive
        }

        print(activeSubscriptions)
    case .failure(let error):
        print(error)
    }
}
```

Supported environments:

```swift
.production
.sandbox
.automatic
```

`.automatic` calls production first and retries sandbox when Apple returns
`21007`. It also retries production when Apple returns `21008`.

Storing the shared secret in an app is convenient but not the strongest security
model because the secret can be extracted from the app binary. For high-value
subscriptions or multi-platform entitlement sync, use your own server with App
Store Server API or server-side receipt validation.

## Scope

- Product loading
- Purchasing
- Restoring purchases
- Transaction observation
- Current entitlement calculation
- Observer blocks for entitlement changes
- App-side receipt validation with configurable production, sandbox, or automatic environment

Server-side verification remains the recommended integration point for stronger security.
