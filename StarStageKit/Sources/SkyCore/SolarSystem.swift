import Foundation
import simd

public enum Body: String, CaseIterable, Sendable {
    case sun, moon, mercury, venus, mars, jupiter, saturn, uranus, neptune

    public var name: String { self == .sun || self == .moon ? "The \(rawValue.capitalized)" : rawValue.capitalized }

    /// Typical brightness, used only for how large to draw it and what to label first.
    var magnitude: Double {
        switch self {
        case .sun: -26
        case .moon: -12
        case .venus: -4.2
        case .jupiter: -2.3
        case .mars: 0.5
        case .mercury: 0.2
        case .saturn: 0.7
        case .uranus: 5.7
        case .neptune: 7.8
        }
    }

    /// Direction from the observer, on the equator of the date.
    func direction(at epoch: Epoch, observer: Observer) -> Vector {
        switch self {
        case .moon:
            let l = (epoch.siderealDegrees + observer.longitude).radians
            let p = observer.latitude.radians
            let ground = 6378.14 * Vector(cos(p) * cos(l), cos(p) * sin(l), sin(p))
            return simd_normalize(moonKilometres(at: epoch) - ground)
        case .sun:
            return simd_normalize(epoch.precession * j2000(-Orbit.earth.position(epoch.centuries)))
        default:
            let v = orbit!.position(epoch.centuries) - Orbit.earth.position(epoch.centuries)
            return simd_normalize(epoch.precession * j2000(v))
        }
    }

    private func j2000(_ v: Vector) -> Vector { eclipticToEquatorial(v, obliquity: 23.43928) }

    private var orbit: Orbit? {
        switch self {
        case .sun, .moon: nil
        case .mercury: .mercury
        case .venus: .venus
        case .mars: .mars
        case .jupiter: .jupiter
        case .saturn: .saturn
        case .uranus: .uranus
        case .neptune: .neptune
        }
    }
}

/// Mean orbital elements and their change per century: JPL's approximate planet positions, valid 1800 to 2050.
private struct Orbit {
    let a, e, i, l, perihelion, node: (Double, Double)

    func position(_ t: Double) -> Vector {
        func at(_ v: (Double, Double)) -> Double { v.0 + v.1 * t }
        let a = at(a), e = at(e), inc = at(i).radians, node = at(node).radians
        let argument = at(perihelion).radians - node
        let mean = (at(l) - at(perihelion)).wrapped360.radians
        var ecc = mean + e * sin(mean)
        for _ in 0..<8 { ecc -= (ecc - e * sin(ecc) - mean) / (1 - e * cos(ecc)) }
        let x = a * (cos(ecc) - e), y = a * (1 - e * e).squareRoot() * sin(ecc)
        let (cw, sw, co, so, ci, si) = (cos(argument), sin(argument), cos(node), sin(node), cos(inc), sin(inc))
        return Vector(
            (cw * co - sw * so * ci) * x + (-sw * co - cw * so * ci) * y,
            (cw * so + sw * co * ci) * x + (-sw * so + cw * co * ci) * y,
            sw * si * x + cw * si * y)
    }

    static let mercury = Orbit(
        a: (0.38709927, 0.00000037), e: (0.20563593, 0.00001906), i: (7.00497902, -0.00594749),
        l: (252.25032350, 149472.67411175), perihelion: (77.45779628, 0.16047689), node: (48.33076593, -0.12534081))
    static let venus = Orbit(
        a: (0.72333566, 0.00000390), e: (0.00677672, -0.00004107), i: (3.39467605, -0.00078890),
        l: (181.97909950, 58517.81538729), perihelion: (131.60246718, 0.00268329), node: (76.67984255, -0.27769418))
    static let earth = Orbit(
        a: (1.00000261, 0.00000562), e: (0.01671123, -0.00004392), i: (-0.00001531, -0.01294668),
        l: (100.46457166, 35999.37244981), perihelion: (102.93768193, 0.32327364), node: (0, 0))
    static let mars = Orbit(
        a: (1.52371034, 0.00001847), e: (0.09339410, 0.00007882), i: (1.84969142, -0.00813131),
        l: (-4.55343205, 19140.30268499), perihelion: (-23.94362959, 0.44441088), node: (49.55953891, -0.29257343))
    static let jupiter = Orbit(
        a: (5.20288700, -0.00011607), e: (0.04838624, -0.00013253), i: (1.30439695, -0.00183714),
        l: (34.39644051, 3034.74612775), perihelion: (14.72847983, 0.21252668), node: (100.47390909, 0.20469106))
    static let saturn = Orbit(
        a: (9.53667594, -0.00125060), e: (0.05386179, -0.00050991), i: (2.48599187, 0.00193609),
        l: (49.95424423, 1222.49362201), perihelion: (92.59887831, -0.41897216), node: (113.66242448, -0.28867794))
    static let uranus = Orbit(
        a: (19.18916464, -0.00196176), e: (0.04725744, -0.00004397), i: (0.77263783, -0.00242939),
        l: (313.23810451, 428.48202785), perihelion: (170.95427630, 0.40805281), node: (74.01692503, 0.04240589))
    static let neptune = Orbit(
        a: (30.06992276, 0.00026291), e: (0.00859048, 0.00005105), i: (1.77004347, 0.00035372),
        l: (-55.12002969, 218.45945325), perihelion: (44.96476227, -0.32241464), node: (131.78422574, -0.00508664))
}

/// The Moon from the Earth's centre, equator of the date: the largest terms of the ELP series (Meeus, ch. 47).
private func moonKilometres(at epoch: Epoch) -> Vector {
    let t = epoch.centuries
    let mean = 218.3164477 + 481267.88123421 * t
    let d = 297.8501921 + 445267.1114034 * t - 0.0018819 * t * t
    let m = 357.5291092 + 35999.0502909 * t
    let p = 134.9633964 + 477198.8675055 * t + 0.0087414 * t * t
    let f = 93.2720950 + 483202.0175233 * t - 0.0036539 * t * t
    func s(_ x: Double) -> Double { sin(x.wrapped360.radians) }
    func c(_ x: Double) -> Double { cos(x.wrapped360.radians) }

    var lon = mean + 6.288774 * s(p) + 1.274027 * s(2 * d - p) + 0.658314 * s(2 * d)
    lon += 0.213618 * s(2 * p) - 0.185116 * s(m) - 0.114332 * s(2 * f)
    lon += 0.058793 * s(2 * d - 2 * p) + 0.057066 * s(2 * d - m - p) + 0.053322 * s(2 * d + p)
    lon += 0.045758 * s(2 * d - m) - 0.040923 * s(m - p) - 0.034720 * s(d) - 0.030383 * s(m + p)
    lon += 0.015327 * s(2 * d - 2 * f) - 0.012528 * s(p + 2 * f) + 0.010980 * s(p - 2 * f)
    var lat = 5.128122 * s(f) + 0.280602 * s(p + f) + 0.277693 * s(p - f) + 0.173237 * s(2 * d - f)
    lat += 0.055413 * s(2 * d - p + f) + 0.046271 * s(2 * d - p - f) + 0.032573 * s(2 * d + f)
    lat += 0.017198 * s(2 * p + f)
    let r = 385000.56 - 20905.355 * c(p) - 3699.111 * c(2 * d - p) - 2955.968 * c(2 * d) - 569.925 * c(2 * p)

    let l = lon.radians, b = lat.radians
    return eclipticToEquatorial(
        r * Vector(cos(b) * cos(l), cos(b) * sin(l), sin(b)), obliquity: epoch.obliquity)
}
