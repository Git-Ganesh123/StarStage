import SkyCore
import SwiftUI

/// Where to go, or how long to wait, when it's cloudy.
struct ClearSkyView: View {
    enum Result: Equatable { case looking, found(ClearSpot), nowhere, failed }

    let observer: Observer
    let clearsHere: Date?
    @State var result = Result.looking
    @State private var attempt = 0
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    answer
                    if let clearsHere {
                        Label("It should clear where you are around \(clearsHere.formatted(date: .omitted, time: .shortened)).",
                              systemImage: "clock")
                    }
                    Text("Cloud forecast by [Open-Meteo.com](https://open-meteo.com/). It gets only your rough location, to about \(distance(11)).")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                .font(.body)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
            }
            .navigationTitle("Clear sky near you")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
            }
        }
        .preferredColorScheme(.dark)
        .presentationDetents([.medium, .large])
        .task(id: attempt) {
            guard result == .looking else { return }
            do { result = try await Clouds().nearestClear(to: observer).map(Result.found) ?? .nowhere }
            catch { if !Task.isCancelled { result = .failed } }
        }
    }

    @ViewBuilder private var answer: some View {
        switch result {
        case .looking:
            HStack(spacing: 12) { ProgressView(); Text("Checking the sky around you…") }
        case .found(let spot):
            Text("\(distance(spot)) \(direction(spot))").font(.title2.weight(.semibold))
            Text("\(forecast(spot)) Forecasts can be wrong, so check before you set\u{00A0}off.")
            wideButton("Open in Maps", icon: "map") {
                let place = String(format: "%.2f,%.2f", locale: Locale(identifier: "en_US_POSIX"), spot.latitude, spot.longitude)
                if let url = URL(string: "https://maps.apple.com/?ll=\(place)&q=Clear%20sky") { openURL(url) }
            }
        case .nowhere:
            Text("Cloudy all around").font(.title2.weight(.semibold))
            Text("There’s no clear sky within \(distance(140)). The names on screen still show what’s behind the clouds.")
        case .failed:
            Text("Couldn’t check the clouds").font(.title2.weight(.semibold))
            Text("Check your internet connection, then try again.")
            wideButton("Try again", icon: "arrow.clockwise") { result = .looking; attempt += 1 }
        }
    }

    private func wideButton(_ title: String, icon: String, _ run: @escaping () -> Void) -> some View {
        Button(action: run) {
            Label(title, systemImage: icon).font(.headline)
                .frame(maxWidth: .infinity, minHeight: 50)
                .foregroundStyle(Palette.night)
                .background(Palette.starlight, in: .capsule)
        }
        .buttonStyle(PressStyle())
    }

    private func forecast(_ spot: ClearSpot) -> String {
        spot.cloud == 0 ? "No cloud expected there within the hour." : "About \(spot.cloud)% cloud expected there within the hour."
    }
    private func distance(_ spot: ClearSpot) -> String { distance(spot.kilometres) }
    private func distance(_ km: Double) -> String {
        Measurement(value: km, unit: UnitLength.kilometers).formatted(.measurement(width: .abbreviated, usage: .road))
    }
    private func direction(_ spot: ClearSpot) -> String {
        Horizontal(azimuth: spot.bearing, altitude: 0).compassPoint
    }
}
