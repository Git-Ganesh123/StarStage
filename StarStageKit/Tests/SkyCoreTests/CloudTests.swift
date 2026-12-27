import Foundation
import Testing
@testable import SkyCore

@Suite struct CloudTests {
    let home = Observer(latitude: -31.2771, longitude: 149.0661)

    private func forecasts(_ cloud: (Clouds.Candidate) -> Int, elevation: (Clouds.Candidate) -> Double = { _ in 200 }) -> [Clouds.Forecast] {
        Clouds.ring(around: home).map {
            Clouds.Forecast(elevation: elevation($0), hourly: .init(time: [0], cloud_cover: [cloud($0)]))
        }
    }

    @Test("only rounded coordinates are sent") func privacy() {
        let url = Clouds.url(for: [Clouds.rounded(home)], hours: 12).absoluteString
        #expect(url.contains("latitude=-31.3&longitude=149.1&"))
        #expect(!url.contains("31.27"))
    }

    @Test("picks the closest ring, then the clearest place in it") func nearest() throws {
        let ring = Clouds.ring(around: home)
        let spot = try #require(Clouds.choose(ring, forecasts { $0.kilometres == 30 ? 80 : $0.bearing == 270 ? 5 : 20 }))
        #expect(spot.kilometres == 70 && spot.bearing == 270 && spot.cloud == 5)
        #expect(spot.longitude < home.longitude && abs(spot.latitude - home.latitude) < 0.05)
    }

    @Test("skips the sea, and says so when nowhere is clear") func seaAndCloud() {
        let ring = Clouds.ring(around: home)
        #expect(Clouds.choose(ring, forecasts({ _ in 0 }, elevation: { _ in 0 })) == nil)
        #expect(Clouds.choose(ring, forecasts { _ in 90 }) == nil)
    }

    @Test("reads one place or several, and finds when it clears") func decoding() throws {
        let one = #"{"elevation":10.0,"hourly":{"time":[0,3600,7200],"cloud_cover":[90,null,10]}}"#
        let hours = try #require(try Clouds.decode(Data(one.utf8)).first).hours
        #expect(Clouds.isCloudy(hours) && Clouds.clears(hours) == Date(timeIntervalSince1970: 7200))
        #expect(try Clouds.decode(Data("[\(one),\(one)]".utf8)).count == 2)
    }
}
