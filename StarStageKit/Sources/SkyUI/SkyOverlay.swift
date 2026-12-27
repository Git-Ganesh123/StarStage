import SkyCore
import SwiftUI

/// Stars, names, the centre circle and the guide arrow, drawn over the camera.
struct SkyOverlay: View {
    let sky: Sky
    let camera: Camera
    let target: SkyObject?
    let isAligning: Bool
    let found: Bool

    var body: some View {
        Canvas { context, size in
            // A dark edge keeps thin white marks readable over a bright picture.
            context.addFilter(.shadow(color: .black.opacity(0.75), radius: 2.5))
            drawLines(context)
            drawObjects(context, size)
            if !isAligning {
                drawCircle(context, size)
                drawArrow(context, size)
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .accessibilityHidden(true)   // the panel below says the same in words
    }

    private func drawLines(_ context: GraphicsContext) {
        var path = Path()
        for (a, b) in sky.lines {
            guard let p = camera.project(a), let q = camera.project(b) else { continue }
            path.move(to: p)
            path.addLine(to: q)
        }
        context.stroke(path, with: .color(.white.opacity(0.32)), lineWidth: 1)
    }

    private func drawObjects(_ context: GraphicsContext, _ size: CGSize) {
        let frame = CGRect(origin: .zero, size: size).insetBy(dx: -20, dy: -20)
        var taken: [CGRect] = []
        var names = 0
        for placed in sky.objects where placed.isUp {
            guard let p = camera.project(placed.direction), frame.contains(p) else { continue }
            let object = placed.object
            let isTarget = object.id == target?.id
            let radius = drawMark(context, object, at: p)

            // Faint stars are named in the panel when centred; naming them all here would hide the sky.
            let bright = object.magnitude < (object.kind == .star ? 2.5 : 4.3)
            guard !object.name.isEmpty, isTarget || (names < 18 && bright) else { continue }
            let text = context.resolve(name(of: object, isTarget: isTarget))
            let area = text.measure(in: CGSize(width: size.width * 0.6, height: 60))
            let box = CGRect(x: p.x - area.width / 2, y: p.y + radius + 5, width: area.width, height: area.height)
            guard isTarget || !taken.contains(where: { $0.intersects(box.insetBy(dx: -4, dy: -2)) }) else { continue }
            taken.append(box)
            names += 1
            context.draw(text, in: box)
        }
    }

    private func name(of object: SkyObject, isTarget: Bool) -> Text {
        if object.kind == .constellation {
            return Text(object.name).font(.footnote.italic()).foregroundStyle(.white.opacity(0.75))
        }
        let important = isTarget || object.kind == .planet || object.kind == .moon || object.kind == .sun
        return Text(object.name).font(.subheadline.weight(.semibold))
            .foregroundStyle(important ? Palette.amber : .white)
    }

    /// Returns the mark's radius, so the name can sit clear of it.
    private func drawMark(_ context: GraphicsContext, _ object: SkyObject, at p: CGPoint) -> Double {
        func circle(_ r: Double) -> Path { Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: 2 * r, height: 2 * r)) }
        switch object.kind {
        case .constellation:
            return 0
        case .moon, .sun:
            // Ring only: the real thing shows through the camera.
            context.stroke(circle(15), with: .color(Palette.amber), lineWidth: 1.5)
            return 15
        case .planet:
            context.fill(circle(3.5), with: .color(Palette.amber))
            return 6
        case .deepSky:
            context.stroke(circle(6), with: .color(.white.opacity(0.7)), style: StrokeStyle(lineWidth: 1, dash: [2, 2.5]))
            return 6
        case .star:
            let r = max(0.7, 3.2 - 0.5 * object.magnitude)
            context.fill(circle(min(r, 4)), with: .color(Palette.starlight.opacity(object.magnitude < 3 ? 1 : 0.7)))
            return r
        }
    }

    private func drawCircle(_ context: GraphicsContext, _ size: CGSize) {
        let c = CGPoint(x: size.width / 2, y: size.height / 2), r = 34.0
        let circle = Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r))
        context.stroke(circle, with: .color(found ? Palette.amber : .white.opacity(0.55)), lineWidth: found ? 2.5 : 1.25)
    }

    private func drawArrow(_ context: GraphicsContext, _ size: CGSize) {
        guard let target, !found, let placed = sky.object(id: target.id), placed.isUp else { return }
        let angle = camera.guideAngle(to: placed.direction)
        let orbit = 62.0
        var arrow = context
        arrow.translateBy(x: size.width / 2 + cos(angle) * orbit, y: size.height / 2 + sin(angle) * orbit)
        arrow.rotate(by: .radians(angle))
        var path = Path()
        path.move(to: CGPoint(x: -7, y: -14))
        path.addLine(to: CGPoint(x: 8, y: 0))
        path.addLine(to: CGPoint(x: -7, y: 14))
        arrow.stroke(path, with: .color(Palette.amber), style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))
    }
}
