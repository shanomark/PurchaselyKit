Pod::Spec.new do |spec|
  spec.name = "PurchaselyKit"
  spec.version = "0.1.1"
  spec.summary = "A StoreKit 2 wrapper with block-based APIs."
  spec.description = <<-DESC
    PurchaselyKit wraps StoreKit 2 product loading, purchasing, restoring,
    transaction observation, entitlement calculation, and app-side receipt
    validation behind a Swift block-based API.
  DESC
  spec.homepage = "https://github.com/shanomark/PurchaselyKit"
  spec.license = { :type => "MIT", :file => "LICENSE" }
  spec.author = { "shanomark" => "shanomark@users.noreply.github.com" }
  spec.source = { :git => "https://github.com/shanomark/PurchaselyKit.git", :tag => spec.version.to_s }
  spec.ios.deployment_target = "15.6"
  spec.swift_version = "5.8"
  spec.source_files = "Sources/PurchaselyKit/**/*.swift"
  spec.frameworks = "StoreKit"
end
