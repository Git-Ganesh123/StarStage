import Foundation
import simd

public typealias Vector = SIMD3<Double>
public typealias Matrix = simd_double3x3

extension Double {
    var radians: Double { self * .pi / 180 }
    var degrees: Double { self * 180 / .pi }
    /// Wraps an angle in degrees into 0..<360.
    var wrapped360: Double {
        let r = truncatingRemainder(dividingBy: 360)
        return r < 0 ? r + 360 : r
    }
}

public struct Observer: Equatable, Sendable {
    public var latitude: Double
    public var longitude: Double
    /// Degrees; east is positive.
    public init(latitude: Double, longitude: Double) {
        self.latitude = latitude
        self.longitude = longitude
    }
}

/// A place in the sky as seen by the observer. Azimuth runs clockwise from true north.
public struct Horizontal: Equatable, Sendable {
    public var azimuth: Double
    public var altitude: Double

    public init(azimuth: Double, altitude: Double) {
        self.azimuth = azimuth
        self.altitude = altitude
    }

    /// From a vector whose axes are north, west, up. Core Motion's true-north frame uses the same axes.
    public init(_ v: Vector) {
        let n = simd_normalize(v)
        altitude = asin(max(-1, min(1, n.z))).degrees
        azimuth = atan2(-n.y, n.x).degrees.wrapped360
    }

    public var vector: Vector {
        let a = azimuth.radians, h = altitude.radians
        return Vector(cos(h) * cos(a), -cos(h) * sin(a), sin(h))
    }

    /// The atmosphere lifts objects near the horizon by up to about half a degree.
    var refracted: Horizontal {
        guard altitude > -1 else { return self }
        let lift = 1.02 / tan((altitude + 10.3 / (altitude + 5.11)).radians) / 60
        return Horizontal(azimuth: azimuth, altitude: min(90, altitude + max(0, lift)))
    }
}

public func angularSeparation(_ a: Vector, _ b: Vector) -> Double {
    atan2(simd_length(simd_cross(a, b)), simd_dot(a, b)).degrees
}

public func equatorialVector(ra: Double, dec: Double) -> Vector {
    let a = ra.radians, d = dec.radians
    return Vector(cos(d) * cos(a), cos(d) * sin(a), sin(d))
}

struct Epoch {
    /// Julian date, universal time.
    let jd: Double
    /// Julian centuries of dynamical time since J2000. The clocks differ by about 69 s in the 2020s.
    let centuries: Double

    init(_ date: Date) {
        jd = date.timeIntervalSince1970 / 86400 + 2_440_587.5
        centuries = (jd + 69.0 / 86400 - 2_451_545) / 36525
    }

    var obliquity: Double { 23.439291 - 0.0130042 * centuries }

    var siderealDegrees: Double {
        let d = jd - 2_451_545, t = d / 36525
        return (280.46061837 + 360.98564736629 * d + 0.000387933 * t * t).wrapped360
    }

    /// Turns J2000 equatorial vectors into the equator and equinox of the date (IAU 1976).
    var precession: Matrix {
        let t = centuries
        let zeta = ((2306.2181 * t + 0.30188 * t * t) / 3600).radians
        let z = ((2306.2181 * t + 1.09468 * t * t) / 3600).radians
        let theta = ((2004.3109 * t - 0.42665 * t * t) / 3600).radians
        let (sa, ca, sz, cz, st, ct) = (sin(zeta), cos(zeta), sin(z), cos(z), sin(theta), cos(theta))
        return Matrix(rows: [
            Vector(ca * ct * cz - sa * sz, -sa * ct * cz - ca * sz, -st * cz),
            Vector(ca * ct * sz + sa * cz, -sa * ct * sz + ca * cz, -st * sz),
            Vector(ca * st, -sa * st, ct),
        ])
    }

    /// Turns equatorial vectors of the date into north, west, up axes for the observer.
    func horizon(for observer: Observer) -> Matrix {
        let p = observer.latitude.radians
        let l = (siderealDegrees + observer.longitude).radians
        return Matrix(rows: [
            Vector(-sin(p) * cos(l), -sin(p) * sin(l), cos(p)),
            Vector(sin(l), -cos(l), 0),
            Vector(cos(p) * cos(l), cos(p) * sin(l), sin(p)),
        ])
    }
}

func eclipticToEquatorial(_ v: Vector, obliquity: Double) -> Vector {
    let e = obliquity.radians
    return Vector(v.x, v.y * cos(e) - v.z * sin(e), v.y * sin(e) + v.z * cos(e))
}
