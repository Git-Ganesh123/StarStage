import Foundation

/// The nearest place that should have a clear sky within the hour.
public struct ClearSpot: Equatable, Sendable {
    public let kilometres: Double
    /// Degrees clockwise from north.
    public let bearing: Double
    /// Percent.
    public let cloud: Int
    public let latitude: Double
    public let longitude: Double
}

/// Cloud forecasts from Open-Meteo. Only coordinates rounded to about 11 km are sent, with nothing else about the user.
public struct Clouds: Sendable {
    public struct Hour: Equatable, Sendable {
        public let start: Date
        /// Percent.
        public let cloud: Int
        public init(start: Date, cloud: Int) {
            self.start = start
            self.cloud = cloud
        }
    }

    static let clearLimit = 25
    static let cloudyLimit = 60

    private let session: URLSession

    public init() {
        // Ephemeral: no cookies and nothing written to disk.
        let settings = URLSessionConfiguration.ephemeral
        settings.timeoutIntervalForRequest = 15
        session = URLSession(configuration: settings)
    }

    /// The next twelve hours where the user is.
    public func here(_ observer: Observer) async throws -> [Hour] {
        try await fetch([Self.rounded(observer)], hours: 12).first?.hours ?? []
    }

    /// Looks 30, 70, then 140 km out in eight directions. Nil when it is cloudy all round.
    public func nearestClear(to observer: Observer) async throws -> ClearSpot? {
        let ring = Self.ring(around: Self.rounded(observer))
        let forecasts = try await fetch(ring.map(\.place), hours: 1)
        return Self.choose(ring, forecasts)
    }

    public static func isCloudy(_ hours: [Hour]) -> Bool { (hours.first?.cloud ?? 0) >= cloudyLimit }

    /// When the sky here should clear, if it does in the hours given.
    public static func clears(_ hours: [Hour]) -> Date? { hours.dropFirst().first { $0.cloud <= clearLimit }?.start }

    // MARK: Pieces, separate so they can be tested without a network

    struct Candidate { let place: Observer; let kilometres, bearing: Double }

    struct Forecast: Decodable {
        struct Hourly: Decodable { let time: [Double]; let cloud_cover: [Int?] }
        let elevation: Double?
        let hourly: Hourly
        var hours: [Hour] {
            zip(hourly.time, hourly.cloud_cover).compactMap { time, cloud in
                cloud.map { Hour(start: Date(timeIntervalSince1970: time), cloud: $0) }
            }
        }
    }

    static func rounded(_ o: Observer) -> Observer {
        Observer(latitude: (o.latitude * 10).rounded() / 10, longitude: (o.longitude * 10).rounded() / 10)
    }

    static func ring(around o: Observer) -> [Candidate] {
        [30.0, 70, 140].flatMap { km in
            stride(from: 0.0, to: 360, by: 45).map { bearing in
                let d = km / 6371, b = bearing.radians, p = o.latitude.radians
                let latitude = asin(sin(p) * cos(d) + cos(p) * sin(d) * cos(b))
                let east = atan2(sin(b) * sin(d) * cos(p), cos(d) - sin(p) * sin(latitude))
                let longitude = (o.longitude + east.degrees + 180).wrapped360 - 180
                return Candidate(place: Observer(latitude: latitude.degrees, longitude: longitude), kilometres: km, bearing: bearing)
            }
        }
    }

    /// The clearest place in the closest ring that has one. Places at sea come back with no height and are skipped.
    static func choose(_ ring: [Candidate], _ forecasts: [Forecast]) -> ClearSpot? {
        zip(ring, forecasts).compactMap { candidate, forecast -> ClearSpot? in
            guard (forecast.elevation ?? 0) > 0, let cloud = forecast.hours.first?.cloud, cloud <= clearLimit else { return nil }
            return ClearSpot(kilometres: candidate.kilometres, bearing: candidate.bearing, cloud: cloud,
                             latitude: candidate.place.latitude, longitude: candidate.place.longitude)
        }.min { ($0.kilometres, $0.cloud) < ($1.kilometres, $1.cloud) }
    }

    static func decode(_ data: Data) throws -> [Forecast] {
        // One place comes back as an object, several as a list.
        let decoder = JSONDecoder()
        if let several = try? decoder.decode([Forecast].self, from: data) { return several }
        return [try decoder.decode(Forecast.self, from: data)]
    }

    static func url(for places: [Observer], hours: Int) -> URL {
        func list(_ value: (Observer) -> Double) -> String {
            places.map { String(format: "%.1f", locale: Locale(identifier: "en_US_POSIX"), value($0)) }.joined(separator: ",")
        }
        var parts = URLComponents(string: "https://api.open-meteo.com/v1/forecast")!
        parts.queryItems = [
            .init(name: "latitude", value: list(\.latitude)), .init(name: "longitude", value: list(\.longitude)),
            .init(name: "hourly", value: "cloud_cover"), .init(name: "forecast_hours", value: String(hours)),
            .init(name: "timeformat", value: "unixtime"), .init(name: "timezone", value: "GMT"),
        ]
        return parts.url!
    }

    private func fetch(_ places: [Observer], hours: Int) async throws -> [Forecast] {
        let (data, response) = try await session.data(from: Self.url(for: places, hours: hours))
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        return try Self.decode(data)
    }
}
