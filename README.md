# PurchaselyKit

PurchaselyKit is a StoreKit 2 wrapper for iOS 15.6+ with Swift block-based APIs.

## Installation

### Swift Package Manager

Add this repository in Xcode:

```swift
.package(url: "https://github.com/shanomark/PurchaselyKit.git", from: "0.1.0")
```

### CocoaPods

```ruby
pod "PurchaselyKit", "~> 0.1.0"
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
    ]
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

## Scope

- Product loading
- Purchasing
- Restoring purchases
- Transaction observation
- Current entitlement calculation
- Observer blocks for entitlement changes

Server-side verification is intentionally left as an integration point for a future version.
