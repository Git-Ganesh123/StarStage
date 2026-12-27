import SwiftUI

/// The entry page's sky: stars wheel slowly around the southern pole, twinkle, and now and then one shoots across.
struct NightSky: View {
    /// Seconds since the page appeared. Zero movement when `still`.
    let time: Double
    let still: Bool
    /// Where words sit, in screen coordinates. Stars fade behind them.
    var words: [CGRect] = []

    private struct Star { let angle, radius, size, brightness, speed, phase: Double; let warm: Bool }

    private static let stars: [Star] = {
        var r = SeededRandom(state: 7)
        return (0..<420).map { _ in
            let bright = pow(Double.random(in: 0...1, using: &r), 5)
            return Star(
                angle: .random(in: 0..<(2 * .pi), using: &r),
                radius: Double.random(in: 0.01...1, using: &r).squareRoot(),
                size: 0.7 + 2.3 * bright, brightness: 0.35 + 0.65 * bright,
                speed: .random(in: 0.6...2.2, using: &r), phase: .random(in: 0..<(2 * .pi), using: &r),
                warm: .random(in: 0..<1, using: &r) < 0.25)
        }
    }()

    var body: some View {
        ZStack {
            Backdrop()
            Canvas { context, size in
                drawStars(context, size)
                if !still { drawShootingStar(context, size) }
            }
            Hills()
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }

    private func drawStars(_ context: GraphicsContext, _ size: CGSize) {
        let pole = CGPoint(x: size.width * 0.68, y: size.height * 0.30)
        let reach = hypot(size.width, size.height) * 0.85
        let turn = still ? 0 : time * 0.004
        for star in Self.stars {
            let a = star.angle + turn
            let p = CGPoint(x: pole.x + cos(a) * star.radius * reach, y: pole.y + sin(a) * star.radius * reach)
            guard p.x > -4, p.x < size.width + 4, p.y > -4, p.y < size.height * 0.92 else { continue }
            let twinkle = still ? 1 : 0.78 + 0.22 * sin(time * star.speed + star.phase)
            let haze = 1 - 0.6 * max(0, p.y / size.height - 0.45)
            let color = star.warm ? Palette.amber : Palette.starlight
            let alpha = star.brightness * twinkle * haze * clearance(p)
            if star.size > 2 {
                let glow = CGRect(x: p.x - star.size * 3, y: p.y - star.size * 3, width: star.size * 6, height: star.size * 6)
                context.fill(Path(ellipseIn: glow), with: .radialGradient(
                    Gradient(colors: [color.opacity(alpha * 0.35), .clear]), center: p, startRadius: 0, endRadius: star.size * 3))
            }
            let dot = CGRect(x: p.x - star.size / 2, y: p.y - star.size / 2, width: star.size, height: star.size)
            context.fill(Path(ellipseIn: dot), with: .color(color.opacity(alpha)))
        }
    }

    private func clearance(_ p: CGPoint) -> Double {
        words.reduce(1) { least, box in
            let away = hypot(max(box.minX - p.x, 0, p.x - box.maxX), max(box.minY - p.y, 0, p.y - box.maxY))
            return min(least, 0.12 + 0.88 * min(1, away / 20))
        }
    }

    /// One every nine seconds, each on its own path.
    private func drawShootingStar(_ context: GraphicsContext, _ size: CGSize) {
        let every = 9.0, lasts = 0.9
        let shifted = time + every - 2.5   // the first comes after 2.5 s
        let t = shifted.truncatingRemainder(dividingBy: every) / lasts
        guard t < 1 else { return }
        var r = SeededRandom(state: UInt64(shifted / every))
        let start = CGPoint(x: size.width * .random(in: 0.35...1, using: &r), y: size.height * .random(in: 0.04...0.2, using: &r))
        let travel = CGVector(dx: -size.width * 0.55, dy: size.width * .random(in: 0.2...0.35, using: &r))
        func at(_ x: Double) -> CGPoint { CGPoint(x: start.x + travel.dx * x, y: start.y + travel.dy * x) }
        let head = at(t), tail = at(max(0, t - 0.3))
        let alpha = sin(.pi * t)
        var path = Path()
        path.move(to: tail)
        path.addLine(to: head)
        context.stroke(path, with: .linearGradient(
            Gradient(colors: [.clear, Palette.starlight.opacity(alpha)]), startPoint: tail, endPoint: head),
            style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
    }
}

/// The parts of the sky that never move, kept out of the animated canvas so they are drawn once.
private struct Backdrop: View {
    var body: some View {
        ZStack {
            LinearGradient(stops: [
                .init(color: Palette.night, location: 0),
                .init(color: Palette.night, location: 0.25),
                .init(color: Palette.dusk, location: 0.68),
                .init(color: Palette.horizon, location: 0.92),
            ], startPoint: .top, endPoint: .bottom)
            Canvas { context, size in
                var r = SeededRandom(state: 21)
                context.addFilter(.blur(radius: size.width * 0.07))
                // The Milky Way: soft clouds strewn along a slanted band.
                for i in 0..<46 {
                    let along = Double(i) / 45
                    let spread = Double.random(in: -1...1, using: &r) * 0.11
                    let x = size.width * (-0.1 + 1.2 * along + spread)
                    let y = size.height * (0.72 - 0.78 * along + spread * 0.6)
                    let w = size.width * .random(in: 0.12...0.34, using: &r)
                    let cloud = CGRect(x: x - w / 2, y: y - w / 2, width: w, height: w * 0.8)
                    let tint = i % 4 == 0 ? Palette.amber : Color(red: 0.60, green: 0.74, blue: 0.88)
                    context.fill(Path(ellipseIn: cloud), with: .color(tint.opacity(0.085)))
                }
            }
        }
    }
}

private struct Hills: View {
    var body: some View {
        Canvas { context, size in
            func ridge(_ base: Double, _ height: Double, _ shift: Double, _ color: Color) {
                var path = Path()
                path.move(to: CGPoint(x: 0, y: size.height))
                for x in stride(from: 0.0, through: size.width + 6, by: 6) {
                    let u = x / size.width * 2 * .pi
                    let h = 0.5 * sin(u * 0.7 + shift) + 0.3 * sin(u * 1.6 + shift * 2) + 0.07 * sin(u * 5 + shift)
                    path.addLine(to: CGPoint(x: x, y: size.height * (base - height * h)))
                }
                path.addLine(to: CGPoint(x: size.width + 6, y: size.height))
                context.fill(path, with: .color(color))
            }
            ridge(0.86, 0.045, 0.6, Color(red: 0.07, green: 0.115, blue: 0.18))
            ridge(0.91, 0.04, 2.9, Palette.ground)
        }
    }
}
