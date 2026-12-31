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

/// The app icon: the Southern Cross over a dark hill.
struct AppIcon: View {
    var body: some View {
        Canvas { context, size in
            let s = size.width
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(
                Gradient(colors: [Palette.night, Palette.dusk, Palette.horizon]),
                startPoint: .zero, endPoint: CGPoint(x: 0, y: s)))
            let stars: [(Double, Double, Double)] = [
                (0.46, 0.70, 0.034), (0.54, 0.18, 0.029), (0.29, 0.44, 0.031), (0.71, 0.35, 0.023), (0.63, 0.53, 0.013)]
            var lines = Path()
            for (a, b) in [(0, 1), (2, 3)] {
                lines.move(to: CGPoint(x: stars[a].0 * s, y: stars[a].1 * s))
                lines.addLine(to: CGPoint(x: stars[b].0 * s, y: stars[b].1 * s))
            }
            context.stroke(lines, with: .color(Palette.amber.opacity(0.55)), lineWidth: s * 0.006)
            for (x, y, r) in stars {
                let p = CGPoint(x: x * s, y: y * s), glow = r * s * 3.6
                context.fill(Path(ellipseIn: CGRect(x: p.x - glow, y: p.y - glow, width: glow * 2, height: glow * 2)),
                             with: .radialGradient(Gradient(colors: [Palette.starlight.opacity(0.45), .clear]),
                                                   center: p, startRadius: 0, endRadius: glow))
                context.fill(Path(ellipseIn: CGRect(x: p.x - r * s, y: p.y - r * s, width: 2 * r * s, height: 2 * r * s)),
                             with: .color(Palette.starlight))
            }
            var hill = Path()
            hill.move(to: CGPoint(x: 0, y: s * 0.90))
            hill.addQuadCurve(to: CGPoint(x: s, y: s * 0.84), control: CGPoint(x: s * 0.55, y: s * 0.74))
            hill.addLine(to: CGPoint(x: s, y: s))
            hill.addLine(to: CGPoint(x: 0, y: s))
            context.fill(hill, with: .color(Palette.ground))
        }
        .frame(width: 512, height: 512)   // 1024 px at the renderer's 2x scale
    }
}
#endif
