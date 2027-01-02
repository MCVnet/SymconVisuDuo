import XCTest

@MainActor final class PhoneTests: XCTestCase {
    let app = XCUIApplication()

    func capture(_ name: String) {
        let image = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        image.name = name
        image.lifetime = .keepAlways
        add(image)
    }

    func openMenu() {
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0)).withOffset(CGVector(dx: 0, dy: 72))
        start.press(forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: 0, dy: 135)))
        XCTAssertTrue(app.buttons["Einstellungen"].waitForExistence(timeout: 3))
    }

    func testDemo() throws {
        continueAfterFailure = false
        app.launchArguments = ["-AppleLanguages", "(de)", "-AppleLocale", "de_DE", "--fresh-ui-test"]
        app.launch()
        XCTAssertTrue(app.staticTexts["SymconVisuDuo, powered by Bluebird Group, © Matthias Vogel"].waitForExistence(timeout: 6))
        capture("Start")
        let server = app.textFields["192.168.1.10 oder https://…"]
        XCTAssertTrue(server.waitForExistence(timeout: 8))
        sleep(1)
        capture("Einstellungen")
        server.tap()
        server.typeText("https://demo.symcon.de")
        app.buttons["Views suchen"].tap()
        let entry = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Demo_FloorEG_Tile")).firstMatch
        XCTAssertTrue(entry.waitForExistence(timeout: 18))
        capture("Views")
        entry.tap()
        app.buttons["Speichern"].tap()
        XCTAssertTrue(app.webViews.firstMatch.waitForExistence(timeout: 12))
        sleep(11)
        capture("IPSView")
        XCUIDevice.shared.orientation = .landscapeLeft
        sleep(4)
        capture("IPSQuer")
        XCUIDevice.shared.orientation = .portrait
        sleep(3)
        openMenu()
        capture("Menü")
        app.buttons["Symcon Kacheln"].firstMatch.tap()
        sleep(4)
        capture("Kacheln")
        XCUIDevice.shared.orientation = .landscapeLeft
        sleep(4)
        capture("KachelnQuer")
        XCUIDevice.shared.orientation = .portrait
        sleep(3)
        openMenu()
        app.buttons["WebFront"].firstMatch.tap()
        sleep(4)
        capture("WebFront")
        app.terminate()
        app.launchArguments.removeAll { $0 == "--fresh-ui-test" }
        app.launch()
        XCTAssertTrue(app.webViews.firstMatch.waitForExistence(timeout: 12))
        openMenu()
        app.buttons["Einstellungen"].tap()
        XCTAssertTrue(server.waitForExistence(timeout: 5))
        XCTAssertEqual(server.value as? String, "https://demo.symcon.de")
    }
}
