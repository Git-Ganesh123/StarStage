import Foundation

/// Which things in the sky someone has kept. Every change carries its time, so lists from two phones can be joined
/// and the latest choice wins, including a removal.
public struct FavouriteList: Equatable, Sendable {
    /// Seconds since 1970 when each was last added, or the same negated when it was last removed.
    public private(set) var changes: [String: Double]

    public init(changes: [String: Double] = [:]) { self.changes = changes }

    public func contains(_ object: SkyObject) -> Bool { changes[object.favouriteKey, default: 0] > 0 }

    public mutating func toggle(_ object: SkyObject, at date: Date = .now) {
        let last = changes[object.favouriteKey, default: 0]
        // Always later than the change it replaces, even if a clock is wrong.
        let time = max(date.timeIntervalSince1970, abs(last) + 1)
        changes[object.favouriteKey] = last > 0 ? -time : time
    }

    public func joined(with other: FavouriteList) -> FavouriteList {
        FavouriteList(changes: changes.merging(other.changes) { a, b in
            abs(a) == abs(b) ? max(a, b) : abs(a) > abs(b) ? a : b
        })
    }
}

extension SkyObject {
    /// Stays the same when the star data is rebuilt, unlike a star's `id`, which is its place in the file.
    var favouriteKey: String { kind == .star ? "star-\(name)" : id }

    /// The Sun is left out: nobody should be guided to stare at it. Faint stars have no name to list.
    public var canBeFavourite: Bool { kind != .sun && !name.isEmpty }
}
