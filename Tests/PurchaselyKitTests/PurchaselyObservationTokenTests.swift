import XCTest
@testable import PurchaselyKit

final class PurchaselyObservationTokenTests: XCTestCase {
    func testCancelRunsCancellationOnce() {
        var cancellationCount = 0
        let token = PurchaselyObservationToken {
            cancellationCount += 1
        }

        token.cancel()
        token.cancel()

        XCTAssertEqual(cancellationCount, 1)
    }
}
