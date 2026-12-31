import Foundation
import Observation
import SkyCore
import SwiftUI

/// Keeps favourites on the phone and copies them through the person's own iCloud, if they use it.
@Observable @MainActor
public final class Favourites {
    private(set) var list = FavouriteList()

    @ObservationIgnored private let phone: UserDefaults?
    @ObservationIgnored private let cloud: NSUbiquitousKeyValueStore?
    private static let key = "favourites"

    /// With neither, favourites last only as long as this object, which suits previews.
    public init(phone: UserDefaults? = nil, cloud: NSUbiquitousKeyValueStore? = nil) {
        self.phone = phone
        self.cloud = cloud
        #if DEBUG
        // Gives each walk-through the same start.
        if ProcessInfo.processInfo.arguments.contains("-clearFavourites") {
            phone?.removeObject(forKey: Self.key)
            cloud?.removeObject(forKey: Self.key)
        }
        #endif
        if let cloud {
            NotificationCenter.default.addObserver(forName: NSUbiquitousKeyValueStore.didChangeExternallyNotification,
                                                   object: cloud, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.sync() }
            }
            cloud.synchronize()
        }
        sync()
    }

    func contains(_ object: SkyObject) -> Bool { list.contains(object) }

    func toggle(_ object: SkyObject) {
        list.toggle(object)
        sync()
    }

    /// Joins what's here, on the phone and in iCloud, then saves wherever that made a difference.
    private func sync() {
        let saved = FavouriteList(changes: phone?.dictionary(forKey: Self.key) as? [String: Double] ?? [:])
        let shared = FavouriteList(changes: cloud?.dictionary(forKey: Self.key) as? [String: Double] ?? [:])
        let joined = list.joined(with: saved).joined(with: shared)
        if joined != list { list = joined }
        if joined != saved { phone?.set(joined.changes, forKey: Self.key) }
        if joined != shared { cloud?.set(joined.changes, forKey: Self.key) }
    }
}

struct FavouriteButton: View {
    let object: SkyObject
    let favourites: Favourites

    /// Counted, because the panel's button changes object as the phone turns, and that shouldn't be felt.
    @State private var taps = 0

    var body: some View {
        let isFavourite = favourites.contains(object)
        Button {
            favourites.toggle(object)
            taps += 1
        } label: {
            Image(systemName: isFavourite ? "heart.fill" : "heart")
                .font(.title3)
                .foregroundStyle(isFavourite ? AnyShapeStyle(Palette.amber) : AnyShapeStyle(.secondary))
                .frame(width: 44, height: 44)
                .contentShape(.rect)
        }
        .buttonStyle(PressStyle())
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .sensoryFeedback(.selection, trigger: taps)
        .accessibilityLabel(isFavourite ? "Remove \(object.name) from favourites" : "Add \(object.name) to favourites")
    }
}
