import Foundation

/// Tracks most-recently-used window IDs (CGWindowID values).
public struct MRUTracker: Equatable {
    public private(set) var recency: [UInt32]
    public let capacity: Int

    public init(ids: [UInt32] = [], capacity: Int = 100) {
        self.capacity = max(capacity, 1)
        var seen = Set<UInt32>()
        var unique: [UInt32] = []
        for id in ids where !seen.contains(id) {
            seen.insert(id)
            unique.append(id)
            if unique.count >= self.capacity { break }
        }
        self.recency = unique
    }

    public mutating func touch(_ id: UInt32) {
        recency.removeAll { $0 == id }
        recency.insert(id, at: 0)
        if recency.count > capacity {
            recency.removeLast(recency.count - capacity)
        }
    }

    public mutating func remove(_ ids: Set<UInt32>) {
        guard !ids.isEmpty else { return }
        recency.removeAll { ids.contains($0) }
    }

    /// Orders items by recency. Items not in the recency list follow in `fallbackIDs`
    /// order (typically the front-to-back z-order), then any remaining items in their
    /// original array order.
    public func ordered<T>(_ items: [T], fallbackIDs: [UInt32], id: (T) -> UInt32) -> [T] {
        var byID: [UInt32: T] = [:]
        var originalOrder: [UInt32] = []
        for item in items {
            let itemID = id(item)
            if byID[itemID] == nil {
                byID[itemID] = item
                originalOrder.append(itemID)
            }
        }
        var result: [T] = []
        var used = Set<UInt32>()
        for itemID in recency where !used.contains(itemID) {
            if let item = byID[itemID] {
                result.append(item)
                used.insert(itemID)
            }
        }
        for itemID in fallbackIDs where !used.contains(itemID) {
            if let item = byID[itemID] {
                result.append(item)
                used.insert(itemID)
            }
        }
        for itemID in originalOrder where !used.contains(itemID) {
            if let item = byID[itemID] {
                result.append(item)
                used.insert(itemID)
            }
        }
        return result
    }
}
