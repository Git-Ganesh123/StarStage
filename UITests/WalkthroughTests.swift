import CoreLocation
import XCTest

/// Walks through every screen in the simulator and keeps a picture of each.
@MainActor
final class WalkthroughTests: XCTestCase {
    private let app = XCUIApplication()

    override func setUp() async throws {
        continueAfterFailure = false
        app.resetAuthorizationStatus(for: .location)
        app.resetAuthorizationStatus(for: .camera)
        XCUIDevice.shared.location = XCUILocation(location: CLLocation(latitude: -33.8599, longitude: 151.2046))
    }

    func testEveryScreen() {
        app.launch()
        XCTAssert(app.buttons["Look up"].waitForExistence(timeout: 10))
        sleep(3); keep("1 Entry, lift")
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Step 2'")).firstMatch.tap()
        sleep(4); keep("2 Entry, follow")
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Step 3'")).firstMatch.tap()
        sleep(4); keep("3 Entry, align")

        app.buttons["Look up"].tap()
        answerAlerts(allow: true)
        XCTAssert(app.buttons["Find"].waitForExistence(timeout: 10))
        let ready = expectation(for: NSPredicate(format: "isEnabled == true"), evaluatedWith: app.buttons["Find"])
        wait(for: [ready], timeout: 30)
        sleep(1); keep("4 Sky")

        app.buttons["Find"].tap()
        XCTAssert(app.navigationBars["Find"].waitForExistence(timeout: 10))
        sleep(2); keep("5 Find")
        app.buttons.matching(NSPredicate(format: "label CONTAINS 'Up now' AND isEnabled == true")).firstMatch.tap()
        XCTAssert(app.buttons["Stop"].waitForExistence(timeout: 10))
        sleep(1); keep("6 Guide")

        app.buttons["Align"].tap()
        XCTAssert(app.buttons["Done"].waitForExistence(timeout: 5))
        app.buttons["Move names right"].tap()
        XCTAssert(app.buttons["Reset"].isEnabled)
        keep("7 Align")
        app.buttons["Reset"].tap()
        XCTAssertFalse(app.buttons["Reset"].isEnabled)
        app.buttons["Done"].tap()
        app.buttons["Stop"].tap()
        XCTAssert(app.buttons["Find"].waitForExistence(timeout: 5))
        app.buttons["How to use StarStage"].tap()
        XCTAssert(app.buttons["Look up"].waitForExistence(timeout: 5))
    }

    /// A favourite shows first in Find, is still there after a restart, and can be removed.
    func testFavourites() {
        app.launchArguments = ["-clearFavourites"]
        app.launch()
        openFind(asksFirst: true)
        XCTAssertFalse(app.staticTexts["Favourites"].exists)
        app.buttons["Add The Moon to favourites"].firstMatch.tap()
        let remove = app.buttons["Remove The Moon from favourites"].firstMatch
        XCTAssert(remove.waitForExistence(timeout: 5))
        sleep(1); keep("19 Find, favourite")

        app.terminate()
        app.launchArguments = []
        app.launch()
        openFind(asksFirst: false)
        XCTAssert(remove.waitForExistence(timeout: 5))
        remove.tap()
        XCTAssert(app.buttons["Add The Moon to favourites"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertFalse(remove.exists)
    }

    private func openFind(asksFirst: Bool) {
        app.buttons["Look up"].tap()
        if asksFirst { answerAlerts(allow: true) }
        let find = app.buttons["Find"]
        XCTAssert(find.waitForExistence(timeout: 10))
        wait(for: [expectation(for: NSPredicate(format: "isEnabled == true"), evaluatedWith: find)], timeout: 30)
        find.tap()
        XCTAssert(app.navigationBars["Find"].waitForExistence(timeout: 10))
    }

    func testWaitingForLocation() {
        app.launchArguments.append("-neverLocate")
        app.launch()
        app.buttons["Pause animation"].tap()
        XCTAssert(app.buttons["Play animation"].waitForExistence(timeout: 5))
        app.buttons["Look up"].tap()
        answerAlerts(allow: true)
        XCTAssert(app.staticTexts["Finding where you are…"].waitForExistence(timeout: 10))
        keep("16 Loading")
        XCTAssert(app.staticTexts["Still looking. Try moving outside or near a window."].waitForExistence(timeout: 25))
        keep("17 Loading, no location yet")
    }

    /// With the camera off, both notices must show, or clear sky can't be reached.
    func testCloudyWithoutCamera() {
        app.launchArguments.append("-pretendCloudy")
        app.launch()
        app.buttons["Look up"].tap()
        answerAlerts(allow: true, camera: false)
        XCTAssert(app.buttons["Camera is off. Turn it on in Settings."].waitForExistence(timeout: 20))
        let cloudy = app.buttons["Cloudy here. Find clear sky"]
        XCTAssert(cloudy.waitForExistence(timeout: 20))
        keep("18 Cloudy, camera off")
        cloudy.tap()
        XCTAssert(app.navigationBars["Clear sky near you"].waitForExistence(timeout: 10))
    }

    func testLocationDenied() {
        app.launch()
        app.buttons["Look up"].tap()
        answerAlerts(allow: false)
        XCTAssert(app.buttons["Open Settings"].waitForExistence(timeout: 10))
        keep("8 Location denied")
    }

    func testCloudy() {
        app.launchArguments.append("-pretendCloudy")
        app.launch()
        app.buttons["Look up"].tap()
        answerAlerts(allow: true)
        let notice = app.buttons["Cloudy here. Find clear sky"]
        XCTAssert(notice.waitForExistence(timeout: 30))
        keep("12 Sky, cloudy")
        notice.tap()
        XCTAssert(app.navigationBars["Clear sky near you"].waitForExistence(timeout: 10))
        // Any answer will do: the forecast is real.
        let looking = app.staticTexts["Checking the sky around you…"]
        let answered = expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: looking)
        wait(for: [answered], timeout: 30)
        keep("13 Clear sky near you")
    }

    func testLargestText() {
        app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        app.launch()
        XCTAssert(app.buttons["Look up"].waitForExistence(timeout: 10))
        sleep(3); keep("9 Entry, largest text")
        XCTAssert(app.buttons["Look up"].isHittable)
        app.swipeUp()
        sleep(1); keep("10 Entry, largest text, scrolled")
        app.buttons["Look up"].tap()
        answerAlerts(allow: true)
        XCTAssert(app.buttons["Find"].waitForExistence(timeout: 10))
        sleep(3); keep("11 Sky, largest text")
        app.buttons["Align"].tap()
        XCTAssert(app.buttons["Done"].waitForExistence(timeout: 5))
        XCTAssert(app.buttons["Done"].isHittable)
        keep("14 Align, largest text")
    }

    func testLocationDeniedLargestText() {
        app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        app.launch()
        app.buttons["Look up"].tap()
        answerAlerts(allow: false)
        XCTAssert(app.buttons["Open Settings"].waitForExistence(timeout: 10))
        keep("15 Location denied, largest text")
    }
}
