import Foundation
import simd

public struct PlacedObject: Identifiable, Sendable {
    public let object: SkyObject
    /// North, west, up.
    public let direction: Vector
    public let position: Horizontal
    public var id: String { object.id }
    public var isUp: Bool { position.altitude > 0 }
}

/// The whole sky for one place and moment.
public struct Sky: Sendable {
    public let date: Date
    public let observer: Observer
    /// Brightest first.
    public let objects: [PlacedObject]
    /// Constellation lines above the horizon, as pairs of directions.
    public let lines: [(Vector, Vector)]
    /// 0 is new, 1 is full.
    public let moonIllumination: Double

    public init(catalogue: Catalogue, observer: Observer, date: Date) {
        self.date = date
        self.observer = observer
        let place = Placer(observer: observer, date: date)
        objects = catalogue.objects.map { object in
            let h = place(object)
            return PlacedObject(object: object, direction: h.vector, position: h)
        }.sorted { $0.object.magnitude < $1.object.magnitude }

        lines = catalogue.figures.flatMap(\.lines).flatMap { line in
            let points = line.map { place($0).vector }
            return zip(points, points.dropFirst()).filter { $0.z > 0 && $1.z > 0 }
        }
        let sun = Body.sun.direction(at: place.epoch, observer: observer)
        let moon = Body.moon.direction(at: place.epoch, observer: observer)
        moonIllumination = (1 - simd_dot(sun, moon)) / 2
    }

    public func object(id: String) -> PlacedObject? { objects.first { $0.id == id } }

    /// The named object closest to a direction, favouring bright ones when several are close together.
    public func nearest(to direction: Vector, within degrees: Double) -> PlacedObject? {
        func score(_ o: PlacedObject) -> Double {
            angularSeparation(o.direction, direction) + 0.3 * max(-2, o.object.magnitude)
        }
        return objects
            .filter { $0.isUp && !$0.object.name.isEmpty && $0.object.kind != .constellation
                && angularSeparation($0.direction, direction) < degrees }
            .min { score($0) < score($1) }
    }

    /// When an object next comes over the horizon, or nil if it doesn't within a day.
    public static func nextRise(of object: SkyObject, observer: Observer, after date: Date) -> Date? {
        func altitude(_ d: Date) -> Double { Placer(observer: observer, date: d)(object).altitude }
        var previous = altitude(date)
        for step in 1...144 {
            let time = date.addingTimeInterval(Double(step) * 600)
            let now = altitude(time)
            if previous <= 0 && now > 0 {
                var low = time.addingTimeInterval(-600), high = time
                for _ in 0..<5 {
                    let middle = low.addingTimeInterval(high.timeIntervalSince(low) / 2)
                    if altitude(middle) > 0 { high = middle } else { low = middle }
                }
                return high
            }
            previous = now
        }
        return nil
    }
}

private struct Placer {
    let epoch: Epoch
    let observer: Observer
    private let horizon: Matrix
    private let fromJ2000: Matrix

    init(observer: Observer, date: Date) {
        epoch = Epoch(date)
        self.observer = observer
        horizon = epoch.horizon(for: observer)
        fromJ2000 = horizon * epoch.precession
    }

    func callAsFunction(_ j2000: Vector) -> Horizontal { Horizontal(fromJ2000 * j2000).refracted }

    func callAsFunction(_ object: SkyObject) -> Horizontal {
        switch object.position {
        case .fixed(let v): self(v)
        case .body(let b): Horizontal(horizon * b.direction(at: epoch, observer: observer)).refracted
        }
    }
}

extension Horizontal {
    /// Plain words, such as "north-east, low down".
    public var words: String {
        if altitude > 75 { return "almost overhead" }
        let height = altitude < 0 ? "below the horizon" : altitude < 20 ? "low down" : altitude < 50 ? "halfway up" : "high up"
        return "\(compassPoint), \(height)"
    }

    /// The nearest of the eight compass points, such as "south-west".
    public var compassPoint: String {
        let names = ["north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west"]
        return names[Int((azimuth / 45).rounded()) % 8]
    }
}
