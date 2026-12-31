#if os(macOS)
import SkyCore
import SwiftUI

/// Still pictures of the screens, drawn on the Mac by the RenderPreviews tool.
@MainActor public enum StillPreviews {
    public static func all() -> [(String, AnyView)] {
        var views: [(String, AnyView)] = []
        for (name, step, time) in [("entry-1", HowToStep.lift, 3.4), ("entry-2", .follow, 1.6), ("entry-3", .align, 4.6)] {
            views.append((name, phone(EntryView(start: {}, step: step, frozenAt: time))))
        }
        views.append(("entry-se-large-text", phone(EntryView(start: {}, step: .lift, frozenAt: 3.4)
            .dynamicTypeSize(.accessibility3), CGSize(width: 375, height: 667))))
        views.append(("sky", phone(sky { _ in })))
        views.append(("sky-guide", phone(sky { m in m.target = m.catalogue.objects.first { $0.id == "saturn" } })))
        views.append(("sky-favourite", phone(sky { m in
            let saturn = m.catalogue.objects.first { $0.id == "saturn" }!
            m.target = saturn
            m.favourites.toggle(saturn)
        })))
        views.append(("sky-align", phone(sky { $0.isAligning = true })))
        views.append(("sky-no-location", phone(sky { $0.locationAccess = .denied })))
        let small = CGSize(width: 375, height: 667)
        views.append(("se-entry", phone(EntryView(start: {}, step: .align, frozenAt: 4.6), small)))
        views.append(("se-constellation", phone(sky { m in m.target = m.catalogue.objects.first { $0.name == "Orion" } }, small)))
        views.append(("se-align-large", phone(sky { $0.isAligning = true }.dynamicTypeSize(.accessibility3), small)))
        views.append(("se-no-location-large", phone(sky { $0.locationAccess = .denied }.dynamicTypeSize(.accessibility3), small)))
        views.append(("se-motion-large", phone(sky { $0.attitude = nil; $0.motionUnavailable = true }.dynamicTypeSize(.accessibility3), small)))
        views.append(("sky-loading", phone(sky { $0.sky = nil })))
        views.append(("sky-cloudy", phone(sky { $0.clouds = [.init(start: .now, cloud: 90)] })))
        views.append(("icon", AnyView(AppIcon())))
        return views
    }

    private static func phone(_ view: some View, _ size: CGSize = CGSize(width: 393, height: 852)) -> AnyView {
        AnyView(view.frame(width: size.width, height: size.height).environment(\.colorScheme, .dark))
    }

    private static func sky(_ change: (SkyModel) -> Void) -> some View {
        let model = SkyModel(favourites: Favourites())
        model.observer = Observer(latitude: -31.28, longitude: 149.07)
        model.refresh(at: Date(timeIntervalSince1970: 1_798_372_800))   // 27 December 2026, 12:00 UTC
        model.attitude = Camera.attitude(lookingAt: Horizontal(azimuth: 45, altitude: 40))
        change(model)
        return SkyScreen(model: model, openSettings: {}, showHelp: {}) { Color.clear }
    }
}

/// The app icon: five stars joined into an S.
struct AppIcon: View {
    var body: some View {
        Canvas { context, size in
            let s = size.width
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(
                Gradient(colors: [Palette.night, Palette.dusk, Palette.horizon]),
                startPoint: .zero, endPoint: CGPoint(x: 0, y: s * 1.25)))
            let stars: [(x: Double, y: Double, r: Double)] = [
                (0.709, 0.2085, 0.0462), (0.313, 0.3185, 0.0567), (0.511, 0.4945, 0.0378),
                (0.698, 0.6815, 0.0567), (0.291, 0.7915, 0.0462)]
            var line = Path()
            line.addLines(stars.map { CGPoint(x: $0.x * s, y: $0.y * s) })
            context.stroke(line, with: .color(Palette.amber.opacity(0.75)),
                           style: StrokeStyle(lineWidth: s * 0.018, lineCap: .round, lineJoin: .round))
            for star in stars {
                let p = CGPoint(x: star.x * s, y: star.y * s), r = star.r * s, glow = r * 2.6
                context.fill(Path(ellipseIn: CGRect(x: p.x - glow, y: p.y - glow, width: glow * 2, height: glow * 2)),
                             with: .radialGradient(Gradient(colors: [Palette.starlight.opacity(0.4), .clear]),
                                                   center: p, startRadius: 0, endRadius: glow))
                context.fill(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: 2 * r, height: 2 * r)),
                             with: .color(Palette.starlight))
            }
        }
        .frame(width: 512, height: 512)   // 1024 px at the renderer's 2x scale
    }
}
#endif
