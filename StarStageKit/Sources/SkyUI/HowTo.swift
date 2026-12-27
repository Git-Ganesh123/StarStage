import SwiftUI

enum HowToStep: Int, CaseIterable, Identifiable {
    case lift, follow, align
    var id: Int { rawValue }

    var title: String {
        switch self {
        case .lift: "Lift your phone to the sky"
        case .follow: "Follow the arrow"
        case .align: "Align the names"
        }
    }
    var text: String {
        switch self {
        case .lift: "Names appear over the stars and planets in front of you."
        case .follow: "Choose something to find, then turn until it’s in the circle."
        case .align: "If they sit to one side, tap Align and drag them onto the real Moon or star."
        }
    }
}

/// A small phone acting out one step. `progress` runs from 0 to 1.
struct HowToStage: View {
    let step: HowToStep
    let progress: Double

    /// The Southern Cross and its pointers, in units of the stage's height from its centre.
    private static let cross: [(CGPoint, Double)] = [
        (CGPoint(x: 0.00, y: 0.17), 5), (CGPoint(x: 0.02, y: -0.17), 4.4),
        (CGPoint(x: -0.11, y: 0.02), 4.6), (CGPoint(x: 0.10, y: -0.05), 3.4), (CGPoint(x: 0.055, y: 0.055), 2.4),
        (CGPoint(x: -0.36, y: 0.10), 4.8), (CGPoint(x: -0.50, y: 0.16), 5.2),
        (CGPoint(x: 0.34, y: -0.22), 3), (CGPoint(x: 0.47, y: 0.12), 3.6), (CGPoint(x: -0.30, y: -0.30), 2.6),
    ]

    var body: some View {
        Canvas { context, size in
            let h = size.height
            let centre = CGPoint(x: size.width / 2, y: h / 2)
            switch step {
            case .lift: drawLift(context, centre, h)
            case .follow: drawFollow(context, centre, h)
            case .align: drawAlign(context, centre, h)
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.large)   // names inside the little phone are part of the drawing
        .accessibilityHidden(true)
    }

    private func drawLift(_ context: GraphicsContext, _ c: CGPoint, _ h: Double) {
        let raised = phase(progress, 0.05, 0.38)
        let names = phase(progress, 0.42, 0.55)
        drawCross(context, c, h, alpha: 0.75)

        var phone = context
        phone.translateBy(x: c.x, y: c.y + h * 0.62 * (1 - raised))
        phone.rotate(by: .degrees(-16 * (1 - raised)))
        phone.opacity = 0.25 + 0.75 * raised
        let screen = drawPhone(phone, h)

        var inside = context
        inside.clip(to: Path(roundedRect: screen.offsetBy(dx: c.x, dy: c.y), cornerRadius: h * 0.07))
        inside.opacity = names
        var lines = Path()
        let p = Self.cross.map { point($0.0, c, h) }
        lines.move(to: p[0]); lines.addLine(to: p[1])
        lines.move(to: p[2]); lines.addLine(to: p[3])
        inside.stroke(lines, with: .color(Palette.amber.opacity(0.6)), lineWidth: 1)
        drawCross(inside, c, h, alpha: 1)
        label(inside, "Acrux", at: CGPoint(x: p[0].x, y: p[0].y + 15))
        label(inside, "Gacrux", at: CGPoint(x: p[1].x, y: p[1].y - 15))
    }

    private func drawFollow(_ context: GraphicsContext, _ c: CGPoint, _ h: Double) {
        let turned = phase(progress, 0.18, 0.62)
        let found = phase(progress, 0.64, 0.74)
        let screen = drawPhone(translated(context, c), h).offsetBy(dx: c.x, dy: c.y)
        var inside = context
        inside.clip(to: Path(roundedRect: screen, cornerRadius: h * 0.07))
        drawCross(inside, CGPoint(x: c.x - h * 0.62 * turned, y: c.y), h, alpha: 0.8)

        let saturn = CGPoint(x: c.x + h * 0.62 * (1 - turned), y: c.y)
        drawSaturn(inside, saturn, h * 0.028)
        ring(inside, c, h * (0.105 - 0.02 * found), found: found)
        var words = inside
        words.opacity = found
        label(words, "Saturn", at: CGPoint(x: c.x, y: c.y + h * 0.15))

        var arrow = inside
        arrow.opacity = 1 - phase(progress, 0.52, 0.62)
        let nudge = 4 * sin(progress * 30)
        chevron(arrow, CGPoint(x: screen.maxX - h * 0.055 + nudge, y: c.y), h * 0.03)
    }

    private func drawAlign(_ context: GraphicsContext, _ c: CGPoint, _ h: Double) {
        let slid = phase(progress, 0.26, 0.6)
        let done = phase(progress, 0.64, 0.74)
        let screen = drawPhone(translated(context, c), h).offsetBy(dx: c.x, dy: c.y)
        var inside = context
        inside.clip(to: Path(roundedRect: screen, cornerRadius: h * 0.07))

        let moon = CGPoint(x: c.x + h * 0.055, y: c.y - h * 0.08)
        drawMoon(inside, moon, h * 0.045)
        let mark = CGPoint(x: moon.x - h * 0.12 * (1 - slid), y: moon.y)
        ring(inside, mark, h * 0.07, found: done)
        label(inside, "The Moon", at: CGPoint(x: mark.x, y: mark.y + h * 0.115))

        // A fingertip that lands, drags and lifts.
        let touch = phase(progress, 0.14, 0.24) * (1 - phase(progress, 0.62, 0.70))
        let tip = CGPoint(x: c.x - h * 0.08 + h * 0.12 * slid, y: c.y + h * 0.20)
        let r = h * (0.055 - 0.012 * touch)
        let circle = Path(ellipseIn: CGRect(x: tip.x - r, y: tip.y - r, width: 2 * r, height: 2 * r))
        inside.fill(circle, with: .color(.white.opacity(0.28 * touch)))
        inside.stroke(circle, with: .color(.white.opacity(0.7 * touch)), lineWidth: 1.5)
    }

    // MARK: Pieces

    private func translated(_ context: GraphicsContext, _ p: CGPoint) -> GraphicsContext {
        var copy = context
        copy.translateBy(x: p.x, y: p.y)
        return copy
    }

    private func point(_ p: CGPoint, _ c: CGPoint, _ h: Double) -> CGPoint { CGPoint(x: c.x + p.x * h, y: c.y + p.y * h) }

    /// Draws a phone centred on the origin and returns its screen.
    @discardableResult
    private func drawPhone(_ context: GraphicsContext, _ h: Double) -> CGRect {
        let body = CGRect(x: -h * 0.225, y: -h * 0.46, width: h * 0.45, height: h * 0.92)
        let bezel = h * 0.014
        let screen = body.insetBy(dx: bezel, dy: bezel)
        // Outer radius is the inner radius plus the bezel.
        context.fill(Path(roundedRect: body, cornerRadius: h * 0.07 + bezel), with: .color(.black))
        context.fill(Path(roundedRect: screen, cornerRadius: h * 0.07), with: .linearGradient(
            Gradient(colors: [Palette.night, Palette.dusk]),
            startPoint: CGPoint(x: 0, y: screen.minY), endPoint: CGPoint(x: 0, y: screen.maxY)))
        context.stroke(Path(roundedRect: body, cornerRadius: h * 0.07 + bezel), with: .color(.white.opacity(0.35)), lineWidth: 1)
        let island = CGRect(x: -h * 0.05, y: screen.minY + h * 0.022, width: h * 0.1, height: h * 0.028)
        context.fill(Path(roundedRect: island, cornerRadius: h * 0.014), with: .color(.black))
        return screen
    }

    private func drawCross(_ context: GraphicsContext, _ c: CGPoint, _ h: Double, alpha: Double) {
        for (position, size) in Self.cross {
            let p = point(position, c, h)
            context.fill(Path(ellipseIn: CGRect(x: p.x - size / 2, y: p.y - size / 2, width: size, height: size)),
                         with: .color(Palette.starlight.opacity(alpha)))
        }
    }

    private func drawSaturn(_ context: GraphicsContext, _ p: CGPoint, _ r: Double) {
        context.fill(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: 2 * r, height: 2 * r)), with: .color(Palette.amber))
        var tilted = translated(context, p)
        tilted.rotate(by: .degrees(-20))
        tilted.stroke(Path(ellipseIn: CGRect(x: -r * 2, y: -r * 0.6, width: r * 4, height: r * 1.2)),
                      with: .color(Palette.starlight), lineWidth: 1.5)
    }

    private func drawMoon(_ context: GraphicsContext, _ p: CGPoint, _ r: Double) {
        let glow = r * 2.6
        context.fill(Path(ellipseIn: CGRect(x: p.x - glow, y: p.y - glow, width: glow * 2, height: glow * 2)),
                     with: .radialGradient(Gradient(colors: [Palette.starlight.opacity(0.3), .clear]),
                                           center: p, startRadius: r * 0.8, endRadius: glow))
        context.fill(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: 2 * r, height: 2 * r)), with: .color(Palette.starlight))
        for (x, y, s) in [(-0.3, -0.25, 0.28), (0.25, 0.1, 0.2), (-0.1, 0.45, 0.16)] {
            context.fill(Path(ellipseIn: CGRect(x: p.x + (x - s) * r, y: p.y + (y - s) * r, width: 2 * s * r, height: 2 * s * r)),
                         with: .color(Palette.horizon.opacity(0.35)))
        }
    }

    private func ring(_ context: GraphicsContext, _ p: CGPoint, _ r: Double, found: Double) {
        let circle = Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: 2 * r, height: 2 * r))
        context.stroke(circle, with: .color(.white.opacity(0.6 * (1 - found))), style: StrokeStyle(lineWidth: 1.5, dash: [4, 4]))
        context.stroke(circle, with: .color(Palette.amber.opacity(found)), lineWidth: 2)
        guard found > 0 else { return }
        var badge = translated(context, CGPoint(x: p.x + r * 0.75, y: p.y - r * 0.75))
        badge.opacity = found
        badge.scaleBy(x: 0.5 + 0.5 * found, y: 0.5 + 0.5 * found)
        badge.draw(Text(Image(systemName: "checkmark.circle.fill")).font(.system(size: 17, weight: .semibold))
            .foregroundStyle(Palette.amber), at: .zero)
    }

    private func label(_ context: GraphicsContext, _ text: String, at p: CGPoint) {
        context.draw(Text(text).font(.system(size: 13, weight: .semibold)).foregroundStyle(.white), at: p)
    }

    private func chevron(_ context: GraphicsContext, _ p: CGPoint, _ s: Double) {
        var path = Path()
        path.move(to: CGPoint(x: p.x - s / 2, y: p.y - s))
        path.addLine(to: CGPoint(x: p.x + s / 2, y: p.y))
        path.addLine(to: CGPoint(x: p.x - s / 2, y: p.y + s))
        context.stroke(path, with: .color(Palette.amber), style: StrokeStyle(lineWidth: 3.5, lineCap: .round, lineJoin: .round))
    }
}
