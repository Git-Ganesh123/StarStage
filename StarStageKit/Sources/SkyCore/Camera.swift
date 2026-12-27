import CoreGraphics
import Foundation
import simd

/// Where the phone points, and how its camera maps directions onto the screen (portrait).
public struct Camera: Equatable, Sendable {
    /// Turns north, west, up vectors into device axes: x right, y up the screen, z out of the screen.
    public var attitude: Matrix
    /// Compass correction in degrees, set when the user slides the labels onto the real sky.
    public var yawOffset: Double
    public var size: CGSize
    /// In points.
    public var focalLength: Double

    public init(attitude: Matrix, yawOffset: Double = 0, size: CGSize, focalLength: Double) {
        self.attitude = attitude
        self.yawOffset = yawOffset
        self.size = size
        self.focalLength = focalLength
    }

    /// The attitude of a phone held upright and looking at the given place.
    public static func attitude(lookingAt h: Horizontal) -> Matrix {
        let look = Horizontal(azimuth: h.azimuth, altitude: max(-89, min(89, h.altitude))).vector
        let right = simd_normalize(simd_cross(look, Vector(0, 0, 1)))
        return Matrix(rows: [right, simd_cross(-look, right), -look])
    }

    /// The preview fills the screen and crops what doesn't fit.
    /// `fieldOfView` is measured along the image's long side, which is vertical in portrait.
    public static func focalLength(fieldOfView: Double, imageLong: Double, imageShort: Double, filling size: CGSize) -> Double {
        let scale = max(size.height / imageLong, size.width / imageShort)
        return imageLong * scale / 2 / tan(fieldOfView.radians / 2)
    }

    private var corrected: Matrix {
        let o = yawOffset.radians
        return attitude * Matrix(rows: [
            Vector(cos(o), -sin(o), 0), Vector(sin(o), cos(o), 0), Vector(0, 0, 1),
        ])
    }

    /// Direction at the centre of the screen.
    public var centre: Vector { corrected.transpose * Vector(0, 0, -1) }

    /// Nil when the direction is behind the phone or more than 80° off its axis.
    public func project(_ direction: Vector) -> CGPoint? {
        let v = corrected * direction
        guard -v.z > 0.17 else { return nil }
        return CGPoint(
            x: size.width / 2 + focalLength * v.x / -v.z,
            y: size.height / 2 - focalLength * v.y / -v.z)
    }

    public func isOnScreen(_ direction: Vector, inset: Double = 0) -> Bool {
        guard let p = project(direction) else { return false }
        return CGRect(origin: .zero, size: size).insetBy(dx: inset, dy: inset).contains(p)
    }

    /// Which way to move the phone, as an angle on screen: 0 is right, positive turns clockwise.
    public func guideAngle(to direction: Vector) -> Double {
        let v = corrected * direction
        // Directly behind there is no best way round, so pick right.
        guard hypot(v.x, v.y) > 0.001 else { return 0 }
        return atan2(-v.y, v.x)
    }

    /// The compass correction after sliding the sky sideways by `points` on screen.
    /// Higher up, the same turn covers less screen, so the slide counts for more degrees.
    public func yawOffset(slidingBy points: Double) -> Double {
        let altitude = Horizontal(centre).altitude.radians
        let change = (points / (focalLength * max(0.25, cos(altitude)))).degrees
        return (yawOffset - change + 180).wrapped360 - 180
    }
}

/// Steadies the labels: small compass noise is averaged out, while real turns are followed at once.
public struct AttitudeSmoother: Sendable {
    private var current: simd_quatd?
    public init() {}

    public mutating func add(_ attitude: Matrix) -> Matrix {
        let new = simd_quatd(attitude).normalized
        guard let old = current else { current = new; return attitude }
        let angle = 2 * acos(min(1, abs(simd_dot(old.vector, new.vector))))
        let next = simd_slerp(old, new, min(1, 0.12 + 6 * angle)).normalized
        current = next
        return Matrix(next)
    }
}
