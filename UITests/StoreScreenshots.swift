import CoreLocation
import XCTest

/// Takes the App Store pictures: Sydney at 9:41 pm on 15 January 2027, with the Moon beside Saturn.
/// Run by the "App Store pictures" workflow, not by the everyday one.
@MainActor
final class StoreScreenshots: XCTestCase {
    private let app = XCUIApplication()

    override func setUp() async throws {
        continueAfterFailure = false
        app.resetAuthorizationStatus(for: .location)
        app.resetAuthorizationStatus(for: .camera)
        XCUIDevice.shared.location = XCUILocation(location: CLLocation(latitude: -33.8599, longitude: 151.2046))
        app.launchArguments = ["-AppleLanguages", "(en-AU)", "-AppleLocale", "en_AU", "-skyTime", "1800009660", "-clearFavourites"]
    }

    func testOrion() {
        open(looking: "24,50")
        sleep(1); keep("1 Orion")
    }

    func testSaturn() {
        open(looking: "303,24")
        choose("Saturn")
        sleep(1); keep("2 Guide to Saturn")
    }

    func testFind() {
        open(looking: "24,50")
        app.buttons["Find"].tap()
        XCTAssert(app.navigationBars["Find"].waitForExistence(timeout: 10))
        // The Moon joins the list first, so Saturn's own row stays on screen below it.
        for name in ["The Moon", "Saturn"] { app.buttons["Add \(name) to favourites"].firstMatch.tap() }
        sleep(2); keep("3 Find")
    }

    func testClearSky() {
        app.launchArguments.append("-pretendCloudy")
        open(looking: "24,50")
        let notice = app.buttons["Cloudy here. Find clear sky"]
        XCTAssert(notice.waitForExistence(timeout: 30))
        notice.tap()
        let looking = app.staticTexts["Checking the sky around you…"]
        let answered = expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: looking)
        wait(for: [answered], timeout: 30)
        sleep(1); keep("4 Clear sky")
    }

    func testEntry() {
        app.launch()
        XCTAssert(app.buttons["Look up"].waitForExistence(timeout: 10))
        sleep(3); keep("5 Entry")
    }

    private func open(looking: String) {
        app.launchArguments += ["-look", looking]
        app.launch()
        app.buttons["Look up"].tap()
        answerAlerts(allow: true)
        let find = app.buttons["Find"]
        XCTAssert(find.waitForExistence(timeout: 10))
        wait(for: [expectation(for: NSPredicate(format: "isEnabled == true"), evaluatedWith: find)], timeout: 30)
    }

    private func choose(_ name: String) {
        app.buttons["Find"].tap()
        XCTAssert(app.navigationBars["Find"].waitForExistence(timeout: 10))
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@ AND isEnabled == true", name)).firstMatch.tap()
        XCTAssert(app.buttons["Stop"].waitForExistence(timeout: 10))
    }
}
