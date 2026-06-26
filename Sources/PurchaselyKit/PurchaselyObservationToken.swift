import Foundation

public final class PurchaselyObservationToken {
    private let cancellation: () -> Void
    private let lock = NSLock()
    private var isCancelled = false

    init(cancellation: @escaping () -> Void) {
        self.cancellation = cancellation
    }

    deinit {
        cancel()
    }

    public func cancel() {
        lock.lock()
        guard !isCancelled else {
            lock.unlock()
            return
        }

        isCancelled = true
        lock.unlock()

        cancellation()
    }
}

final class PurchaselyObserverStore {
    typealias Observer = ([PurchaselyEntitlement]) -> Void

    private let queue = DispatchQueue(label: "com.purchaselykit.observers", attributes: .concurrent)
    private var observers = [UUID: Observer]()

    func add(_ observer: @escaping Observer) -> PurchaselyObservationToken {
        let id = UUID()

        queue.sync(flags: .barrier) {
            self.observers[id] = observer
        }

        return PurchaselyObservationToken { [weak self] in
            self?.remove(id: id)
        }
    }

    func notify(_ entitlements: [PurchaselyEntitlement], callbackQueue: DispatchQueue) {
        let currentObservers = queue.sync { Array(observers.values) }

        for observer in currentObservers {
            callbackQueue.async {
                observer(entitlements)
            }
        }
    }

    private func remove(id: UUID) {
        queue.sync(flags: .barrier) {
            self.observers[id] = nil
        }
    }
}
