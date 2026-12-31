import SkyCore
import SwiftUI

/// Everything with a name, grouped, with where it is now or when it rises.
struct FindView: View {
    let sky: Sky
    let favourites: Favourites
    let choose: (SkyObject) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var search = ""
    @State private var rises: [String: Date]?

    private static let groups: [(String, [SkyObject.Kind])] = [
        ("Moon and planets", [.moon, .planet]), ("Constellations", [.constellation]),
        ("Bright stars", [.star]), ("Clusters, clouds and galaxies", [.deepSky]),
    ]

    var body: some View {
        NavigationStack {
            List {
                let kept = matches(Self.groups.flatMap(\.1)).filter { favourites.contains($0.object) }
                if !kept.isEmpty {
                    Section("Favourites") { ForEach(kept) { row($0) } }
                }
                ForEach(Self.groups, id: \.0) { title, kinds in
                    let items = matches(kinds)
                    if !items.isEmpty {
                        Section(title) { ForEach(items) { row($0) } }
                    }
                }
                if search.isEmpty {
                    Section("About") {
                        Text("The sky is worked out on this phone. Only your rough location is sent, to check for cloud. Favourites are kept on this phone and in your own iCloud. There are no accounts and no tracking.")
                            .font(.footnote).foregroundStyle(.secondary)
                        NavigationLink("Star data and licence") { LicenceView() }
                    }
                }
            }
            .overlay {
                if Self.groups.allSatisfy({ matches($0.1).isEmpty }) {
                    if searchesForSun {
                        ContentUnavailableView("The Sun is left out", systemImage: "sun.max",
                                               description: Text("Looking straight at it can harm your eyes, so StarStage won’t guide you there."))
                    } else {
                        ContentUnavailableView.search(text: search)
                    }
                }
            }
            .searchable(text: $search, prompt: "Planet, star or constellation")
            .navigationTitle("Find")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
            }
        }
        .preferredColorScheme(.dark)
        .task {
            // Hundreds of searches through the next day, so they stay off the main thread.
            let sky = sky
            rises = await Task.detached(priority: .userInitiated) {
                var rises: [String: Date] = [:]
                for placed in sky.objects where !placed.isUp && !placed.object.name.isEmpty {
                    rises[placed.id] = Sky.nextRise(of: placed.object, observer: sky.observer, after: sky.date)
                }
                return rises
            }.value
        }
    }

    private var searchesForSun: Bool {
        ["sun", "the sun"].contains(search.trimmingCharacters(in: .whitespaces).lowercased())
    }

    /// Things that are up come first. The Sun is left out: nobody should be guided to stare at it.
    private func matches(_ kinds: [SkyObject.Kind]) -> [PlacedObject] {
        let found = sky.objects.filter {
            kinds.contains($0.object.kind) && !$0.object.name.isEmpty
                && (search.isEmpty || $0.object.name.localizedStandardContains(search))
        }
        return found.filter(\.isUp) + found.filter { !$0.isUp }
    }

    private func row(_ placed: PlacedObject) -> some View {
        HStack(spacing: 4) {
            if placed.isUp {
                Button {
                    choose(placed.object)
                    dismiss()
                } label: { rowContent(placed) }
                .buttonStyle(.plain)
            } else {
                rowContent(placed).accessibilityElement(children: .combine)
            }
            FavouriteButton(object: placed.object, favourites: favourites)
        }
    }

    private func rowContent(_ placed: PlacedObject) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(placed.object.name).font(.body.weight(.semibold)).foregroundStyle(.primary)
                Text(status(placed)).font(.subheadline).monospacedDigit().foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .frame(minHeight: 44)
        .contentShape(.rect)
    }

    private func status(_ placed: PlacedObject) -> String {
        if placed.isUp {
            let words = placed.position.words
            return "Up now, \(words)"
        }
        guard let rises else { return "Below the horizon now" }
        guard let rise = rises[placed.id] else { return "Doesn’t rise here today" }
        return "Rises at \(rise.formatted(date: .omitted, time: .shortened))"
    }
}

private struct LicenceView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("Star positions, names and constellation lines come from d3-celestial by Olaf Frohn.")
                Text(Catalogue.licence).font(.footnote).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
        }
        .navigationTitle("Star data")
    }
}
