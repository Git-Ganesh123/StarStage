import SkyCore
import SwiftUI

/// Stars, names, the centre circle and the guide arrow, drawn over the camera.
struct SkyOverlay: View {
    let sky: Sky
    let camera: Camera
    let target: SkyObject?
    let isAligning: Bool
    let found: Bool
    /// The status bar's height. Names stay out of it.
    var topInset = 0.0

    var body: some View {
        Canvas { context, size in
            // A dark edge keeps thin white marks readable over a bright picture.
            context.addFilter(.shadow(color: .black.opacity(0.75), radius: 2.5))
            let (marks, names) = layout(context, size)
            drawLines(context, around: names.map(\.box))
            for mark in marks { drawMark(context, mark.object, at: mark.point) }
            for name in names { context.draw(name.text, in: name.box) }
            if !isAligning {
                drawCircle(context, size)
                drawArrow(context, size)
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .accessibilityHidden(true)   // the panel below says the same in words
    }

    private struct Mark { let object: SkyObject; let point: CGPoint }
    private struct Name { let text: GraphicsContext.ResolvedText; let box: CGRect }

    /// Decides what shows where before anything is drawn, so the lines can leave room for the names.
    private func layout(_ context: GraphicsContext, _ size: CGSize) -> ([Mark], [Name]) {
        let frame = CGRect(origin: .zero, size: size).insetBy(dx: -20, dy: -20)
        var marks: [Mark] = []
        var names: [Name] = []
        func add(_ placed: PlacedObject, isTarget: Bool) {
            guard placed.isUp, let p = camera.project(placed.direction), frame.contains(p) else { return }
            let object = placed.object
            marks.append(Mark(object: object, point: p))

            // Faint stars are named in the panel when centred; naming them all here would hide the sky.
            let bright = object.magnitude < (object.kind == .star ? 2.5 : 4.3)
            guard !object.name.isEmpty, isTarget || (names.count < 18 && bright) else { return }
            let text = context.resolve(name(of: object))
            let area = text.measure(in: CGSize(width: size.width * 0.6, height: 60))
            let box = CGRect(x: p.x - area.width / 2, y: p.y + radius(of: object) + 5, width: area.width, height: area.height)
            guard box.minY >= topInset, !names.contains(where: { $0.box.intersects(box.insetBy(dx: -4, dy: -2)) }) else { return }
            names.append(Name(text: text, box: box))
        }
        // The target goes first, so no other name takes its place.
        if let target, let placed = sky.object(id: target.id) { add(placed, isTarget: true) }
        for placed in sky.objects where placed.id != target?.id { add(placed, isTarget: false) }
        return (marks, names)
    }

    private func drawLines(_ context: GraphicsContext, around names: [CGRect]) {
        var path = Path()
        for (a, b) in sky.lines {
            guard let p = camera.project(a), let q = camera.project(b) else { continue }
            path.move(to: p)
            path.addLine(to: q)
        }
        var gaps = Path()
        for box in names { gaps.addRect(box.insetBy(dx: -3, dy: -1)) }
        var clipped = context
        clipped.clip(to: gaps, options: .inverse)
        clipped.stroke(path, with: .color(.white.opacity(0.32)), lineWidth: 1)
    }

    /// Amber marks the Moon and planets, until there's a target. Then it marks only that.
    private func isAmber(_ object: SkyObject) -> Bool {
        if let target { return object.id == target.id }
        return [.planet, .moon, .sun].contains(object.kind)
    }

    private func name(of object: SkyObject) -> Text {
        let amber = isAmber(object)
        if object.kind == .constellation {
            return Text(object.name).font(amber ? .subheadline.weight(.semibold).italic() : .footnote.italic())
                .foregroundStyle(amber ? Palette.amber : .white.opacity(0.75))
        }
        return Text(object.name).font(.subheadline.weight(.semibold)).foregroundStyle(amber ? Palette.amber : .white)
    }

    /// How far a mark reaches, so the name can sit clear of it.
    private func radius(of object: SkyObject) -> Double {
        switch object.kind {
        case .constellation: 0
        case .moon, .sun: 15
        case .planet, .deepSky: 6
        case .star: min(4, max(0.7, 3.2 - 0.5 * object.magnitude))
        }
    }

    private func drawMark(_ context: GraphicsContext, _ object: SkyObject, at p: CGPoint) {
        func circle(_ r: Double) -> Path { Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: 2 * r, height: 2 * r)) }
        let r = radius(of: object)
        let amber = isAmber(object)
        switch object.kind {
        case .constellation:
            break
        case .moon, .sun:
            // Ring only: the real thing shows through the camera.
            context.stroke(circle(r), with: .color(amber ? Palette.amber : Palette.starlight), lineWidth: 1.5)
        case .planet:
            context.fill(circle(3.5), with: .color(amber ? Palette.amber : Palette.starlight))
        case .deepSky:
            context.stroke(circle(r), with: .color(amber ? Palette.amber : .white.opacity(0.7)),
                           style: StrokeStyle(lineWidth: 1, dash: [2, 2.5]))
        case .star:
            context.fill(circle(r), with: .color(amber ? Palette.amber : Palette.starlight.opacity(object.magnitude < 3 ? 1 : 0.7)))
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
