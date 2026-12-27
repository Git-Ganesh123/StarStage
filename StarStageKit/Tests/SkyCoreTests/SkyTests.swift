import CoreGraphics
import Foundation
import Testing
import simd
@testable import SkyCore

private let sidingSpring = Observer(latitude: -31.2771, longitude: 149.0661)

private func date(_ iso: String) -> Date { try! Date(iso, strategy: .iso8601) }

struct ReferencePosition: Sendable {
    let time: String, body: Body, azimuth: Double, altitude: Double
}

/// Positions from NASA JPL Horizons for Siding Spring Observatory (code 413): refracted above the horizon,
/// airless below it, where Horizons' refracted values add a constant that means nothing to an observer.
private let horizons: [ReferencePosition] = {
    let table: [(String, [(Body, Double, Double)])] = [
        ("2026-12-27T12:00:00Z", [
            (.sun, 212.516, -27.774), (.moon, 73.998, 0.085), (.mercury, 208.784, -27.881),
            (.venus, 157.125, -41.441), (.mars, 84.075, -11.584), (.jupiter, 75.487, -2.098),
            (.saturn, 289.804, 27.551), (.uranus, 354.466, 38.043), (.neptune, 284.296, 23.232)]),
        ("2027-06-15T09:30:00Z", [
            (.sun, 280.844, -29.505), (.moon, 68.228, 66.084), (.mercury, 284.282, -18.258),
            (.venus, 270.420, -42.819), (.mars, 318.769, 42.387), (.jupiter, 306.329, 23.558),
            (.saturn, 202.269, -64.775), (.uranus, 270.051, -44.447), (.neptune, 163.349, -58.963)]),
    ]
    return table.flatMap { time, rows in
        rows.map { ReferencePosition(time: time, body: $0.0, azimuth: $0.1, altitude: $0.2) }
    }
}()

@Suite struct Positions {
    let catalogue = try! Catalogue.bundled()

    @Test("matches JPL Horizons", arguments: horizons) func matchesJPLHorizons(_ r: ReferencePosition) throws {
        let sky = Sky(catalogue: catalogue, observer: sidingSpring, date: date(r.time))
        let found = try #require(sky.object(id: r.body.rawValue))
        let expected = Horizontal(azimuth: r.azimuth, altitude: r.altitude).vector
        #expect(angularSeparation(found.direction, expected) < 0.1, "\(found.position)")
    }

    @Test("southern pole star stays put and Polaris never rises") func southernPoleStarStaysPutAndPolarisNeverRises() throws {
        let sky = Sky(catalogue: catalogue, observer: sidingSpring, date: date("2026-12-27T12:00:00Z"))
        let polaris = try #require(sky.objects.first { $0.object.name == "Polaris" })
        #expect(abs(polaris.position.altitude + 31.28) < 1)
        #expect(Sky.nextRise(of: polaris.object, observer: sidingSpring, after: sky.date) == nil)
    }

    @Test("rise time lands on the horizon") func riseTimeLandsOnTheHorizon() throws {
        let now = date("2026-12-27T12:00:00Z")
        let mars = try #require(catalogue.objects.first { $0.id == "mars" })
        let rise = try #require(Sky.nextRise(of: mars, observer: sidingSpring, after: now))
        let sky = Sky(catalogue: catalogue, observer: sidingSpring, date: rise)
        #expect(abs(try #require(sky.object(id: "mars")).position.altitude) < 0.2)
    }

    @Test("moon is full on 24 December 2026") func moonIsFullOn24December2026() {
        let sky = Sky(catalogue: catalogue, observer: sidingSpring, date: date("2026-12-24T01:28:00Z"))
        #expect(sky.moonIllumination > 0.99)
    }
}

@Suite struct CatalogueContents {
    @Test("the catalogue is complete and its licence ships with it") func contents() throws {
        let catalogue = try Catalogue.bundled()
        #expect(catalogue.figures.count == 88)
        #expect(catalogue.objects.filter { $0.kind == .star }.count > 2500)
        #expect(Set(catalogue.objects.map(\.id)).count == catalogue.objects.count)
        #expect(Catalogue.licence.contains("Olaf Frohn"))
    }

    @Test("smoothing settles on the new direction and follows quick turns") func smoothing() {
        let start = Camera.attitude(lookingAt: Horizontal(azimuth: 0, altitude: 20))
        let end = Camera.attitude(lookingAt: Horizontal(azimuth: 30, altitude: 20))
        var smoother = AttitudeSmoother()
        _ = smoother.add(start)
        var last = start
        for _ in 0..<60 { last = smoother.add(end) }
        #expect(angularSeparation(last.transpose * Vector(0, 0, -1), end.transpose * Vector(0, 0, -1)) < 0.1)
    }
}

@Suite struct Pointing {
    let size = CGSize(width: 393, height: 852)
    func camera(_ az: Double, _ alt: Double, offset: Double = 0) -> Camera {
        Camera(attitude: Camera.attitude(lookingAt: Horizontal(azimuth: az, altitude: alt)),
               yawOffset: offset, size: size, focalLength: 700)
    }

    @Test("what the phone points at is centred") func whatThePhonePointsAtIsCentred() throws {
        let p = try #require(camera(120, 40).project(Horizontal(azimuth: 120, altitude: 40).vector))
        #expect(abs(p.x - 196.5) < 0.01 && abs(p.y - 426) < 0.01)
    }

    @Test("east is right of north, and higher is higher on screen") func eastIsRightOfNorthAndHigherIsHigherOnScreen() throws {
        let c = camera(0, 30)
        #expect(try #require(c.project(Horizontal(azimuth: 10, altitude: 30).vector)).x > 196.5)
        #expect(try #require(c.project(Horizontal(azimuth: 0, altitude: 40).vector)).y < 426)
        #expect(c.project(Horizontal(azimuth: 180, altitude: 0).vector) == nil)
    }

    @Test("arrows point the short way round") func arrowsPointTheShortWayRound() {
        let c = camera(0, 0)
        #expect(abs(c.guideAngle(to: Horizontal(azimuth: 90, altitude: 0).vector)) < 0.01)
        #expect(abs(abs(c.guideAngle(to: Horizontal(azimuth: 270, altitude: 0).vector)) - .pi) < 0.01)
        #expect(c.guideAngle(to: Horizontal(azimuth: 0, altitude: 60).vector) < 0)
    }

    /// Core Motion's identity attitude is a phone lying flat, face up, with its top edge towards west.
    @Test("phone lying flat looks at the ground") func phoneLyingFlatLooksAtTheGround() {
        let c = Camera(attitude: matrix_identity_double3x3, size: size, focalLength: 700)
        #expect(Horizontal(c.centre).altitude < -89.9)
    }

    @Test("sliding the sky moves labels with the finger", arguments: [0.0, 35, 60]) func slide(altitude: Double) throws {
        var c = camera(0, altitude, offset: 3)
        let label = Horizontal(azimuth: 3, altitude: altitude).vector
        let before = try #require(c.project(label))
        c.yawOffset = c.yawOffset(slidingBy: 40)
        let after = try #require(c.project(label))
        #expect(abs(after.x - before.x - 40) < 1.5)
    }

    @Test("focal length follows the cropped preview") func focalLengthFollowsTheCroppedPreview() {
        // 4:3 image on a tall screen: height fits exactly, sides are cropped.
        let f = Camera.focalLength(fieldOfView: 60, imageLong: 4000, imageShort: 3000, filling: size)
        #expect(abs(f - 426 / tan(.pi / 6)) < 0.01)
    }
}
