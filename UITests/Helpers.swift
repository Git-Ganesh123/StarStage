import XCTest

@MainActor
extension XCTestCase {
    /// Answers the location question, then the camera question that follows a yes.
    func answerAlerts(allow: Bool, camera: Bool = true) {
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        func answer(_ subject: String, _ button: String) {
            let alert = springboard.alerts.containing(NSPredicate(format: "label CONTAINS[c] %@", subject)).firstMatch
            guard alert.waitForExistence(timeout: 20) else { return XCTFail("No question about \(subject)") }
            alert.buttons[button].tap()
        }
        answer("location", allow ? "Allow While Using App" : "Don’t Allow")
        if allow { answer("camera", camera ? "Allow" : "Don’t Allow") }
    }

    func keep(_ name: String) {
        let picture = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        picture.name = name
        picture.lifetime = .keepAlways
        add(picture)
    }
}
