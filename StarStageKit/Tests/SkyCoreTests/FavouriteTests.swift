import Foundation
import Testing
@testable import SkyCore
@testable import SkyUI

@Suite struct FavouriteTests {
    let catalogue = try! Catalogue.bundled()
    let start = Date(timeIntervalSince1970: 1_800_000_000)

    private func object(_ name: String) throws -> SkyObject {
        try #require(catalogue.objects.first { $0.name == name })
    }

    @Test("adds and removes") func addsAndRemoves() throws {
        let orion = try object("Orion")
        var list = FavouriteList()
        #expect(!list.contains(orion))
        list.toggle(orion, at: start)
        #expect(list.contains(orion))
        list.toggle(orion, at: start.addingTimeInterval(-500))   // a clock set back still counts as later
        #expect(!list.contains(orion))
    }

    @Test("two phones agree, and the latest choice wins") func twoPhonesAgree() throws {
        let orion = try object("Orion"), sirius = try object("Sirius")
        var one = FavouriteList()
        one.toggle(orion, at: start)
        var two = one
        two.toggle(orion, at: start.addingTimeInterval(60))
        one.toggle(sirius, at: start.addingTimeInterval(30))
        #expect(one.joined(with: two) == two.joined(with: one))
        #expect(!one.joined(with: two).contains(orion))
        #expect(one.joined(with: two).contains(sirius))
    }

    @Test("saved on the phone, and still there next time") @MainActor func savedOnThePhone() throws {
        let orion = try object("Orion")
        let phone = try #require(UserDefaults(suiteName: "FavouriteTests"))
        phone.removePersistentDomain(forName: "FavouriteTests")
        defer { phone.removePersistentDomain(forName: "FavouriteTests") }
        Favourites(phone: phone).toggle(orion)
        let next = Favourites(phone: phone)
        #expect(next.contains(orion))
        next.toggle(orion)
        #expect(!Favourites(phone: phone).contains(orion))
    }

    @Test("every named thing has its own key") func keysAreUnique() {
        let keys = catalogue.objects.filter(\.canBeFavourite).map(\.favouriteKey)
        #expect(Set(keys).count == keys.count)
    }
}
