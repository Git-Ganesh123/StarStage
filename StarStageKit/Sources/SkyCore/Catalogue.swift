import Foundation

public struct SkyObject: Identifiable, Equatable, Sendable {
    public enum Kind: String, Sendable {
        case star, planet, moon, sun, constellation, deepSky
    }
    enum Position: Equatable, Sendable {
        case fixed(Vector)   // J2000 equatorial
        case body(Body)
    }

    public let id: String
    /// Empty for the faint stars that have no proper name.
    public let name: String
    public let kind: Kind
    public let magnitude: Double
    /// One short line, such as "Star in Orion".
    public let detail: String
    let position: Position
}

public struct ConstellationFigure: Sendable {
    public let name: String
    /// Each line is a run of J2000 equatorial vectors.
    let lines: [[Vector]]
}

public struct Catalogue: Sendable {
    public let objects: [SkyObject]
    public let figures: [ConstellationFigure]

    private struct File: Decodable {
        struct Star: Decodable { let n: String?; let c: String?; let ra, dec, mag: Double }
        struct Figure: Decodable { let n: String; let ra, dec: Double; let lines: [[[Double]]] }
        struct Deep: Decodable { let n, d: String; let ra, dec, mag: Double }
        let stars: [Star]
        let constellations: [Figure]
        let deepSky: [Deep]
    }

    /// The star data's licence, which must be shown inside the app.
    public static var licence: String {
        Bundle.module.url(forResource: "sky-licence", withExtension: "txt")
            .flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? ""
    }

    /// The sky data shipped with the app.
    public static func bundled() throws -> Catalogue {
        guard let url = Bundle.module.url(forResource: "sky", withExtension: "json") else {
            throw CocoaError(.fileNoSuchFile)
        }
        let file = try JSONDecoder().decode(File.self, from: Data(contentsOf: url))

        var objects = Body.allCases.map { body in
            let kind: SkyObject.Kind = body == .sun ? .sun : body == .moon ? .moon : .planet
            let detail = switch body {
            case .sun: "Never look at it directly"
            case .moon: "Our nearest neighbour"
            case .uranus: "Planet, needs binoculars"
            case .neptune: "Planet, needs a telescope"
            default: "Planet"
            }
            return SkyObject(id: body.rawValue, name: body.name, kind: kind, magnitude: body.magnitude,
                             detail: detail, position: .body(body))
        }
        objects += file.constellations.map {
            SkyObject(id: "con-\($0.n)", name: $0.n, kind: .constellation, magnitude: 1.6, detail: "Constellation",
                      position: .fixed(equatorialVector(ra: $0.ra, dec: $0.dec)))
        }
        objects += file.deepSky.map {
            SkyObject(id: "deep-\($0.n)", name: $0.n, kind: .deepSky, magnitude: $0.mag, detail: $0.d,
                      position: .fixed(equatorialVector(ra: $0.ra, dec: $0.dec)))
        }
        objects += file.stars.enumerated().map { index, star in
            SkyObject(id: "star-\(index)", name: star.n ?? "", kind: .star, magnitude: star.mag,
                      detail: star.c.map { "Star in \($0)" } ?? "Star",
                      position: .fixed(equatorialVector(ra: star.ra, dec: star.dec)))
        }
        let figures = file.constellations.map { figure in
            ConstellationFigure(name: figure.n, lines: figure.lines.map { line in
                line.map { equatorialVector(ra: $0[0], dec: $0[1]) }
            })
        }
        return Catalogue(objects: objects, figures: figures)
    }
}
