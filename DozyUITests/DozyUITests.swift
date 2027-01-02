import XCTest

final class DozyUITests: XCTestCase {
    @MainActor
    func testPopSaveAndUndo() {
        let app = XCUIApplication()
        app.launchArguments = ["--sample"]
        app.launch()
        XCTAssertTrue(app.staticTexts["8 days in a row"].exists || app.buttons["hold-to-pop"].waitForExistence(timeout: 40))
        capture("1-today")
        XCTAssertTrue(pop(app))
        sleep(1)
        capture("2-taken")
        app.tabBars.buttons["History"].tap()
        app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'day-' AND value == 'Taken'")).firstMatch.tap()
        XCTAssertTrue(app.staticTexts["day-detail"].label.contains("taken at"))
        capture("5-history")
        app.tabBars.buttons["Refills"].tap()
        XCTAssertTrue(app.staticTexts["17"].waitForExistence(timeout: 20))
        capture("6-refills")
        app.tabBars.buttons["You"].tap()
        capture("7-you")
        app.terminate()

        app.launchArguments = []
        app.launch()
        XCTAssertTrue(app.buttons["hold-to-pop"].waitForExistence(timeout: 40))
        app.buttons["hold-to-pop"].press(forDuration: 0.3)
        XCTAssertFalse(app.buttons["Undo"].exists)
        XCTAssertTrue(pop(app))
        app.terminate()

        app.launch()
        XCTAssertTrue(app.buttons["Undo"].waitForExistence(timeout: 40))
        capture("3-saved")
        app.buttons["Undo"].tap()
        app.buttons["I haven't taken it. Undo"].firstMatch.tap()
        XCTAssertTrue(app.buttons["hold-to-pop"].waitForExistence(timeout: 20))
        sleep(1)
        capture("4-undone")
    }

    @MainActor
    func testDarkAndForgottenDay() {
        XCUIDevice.shared.appearance = .dark
        defer { XCUIDevice.shared.appearance = .light }
        let app = XCUIApplication()
        app.launchArguments = ["--sample"]
        app.launch()
        XCTAssertTrue(app.buttons["hold-to-pop"].waitForExistence(timeout: 40))
        capture("11-dark-today")
        app.tabBars.buttons["History"].tap()
        let missed = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'day-' AND value == 'Missed'")).firstMatch
        if !missed.exists { app.buttons["Previous month"].tap() }
        XCTAssertTrue(missed.waitForExistence(timeout: 20))
        missed.tap()
        app.buttons["fix-day"].tap()
        XCTAssertTrue(app.staticTexts["day-detail"].label.contains("taken, no time"))
        capture("12-dark-history")
        app.tabBars.buttons["You"].tap()
        capture("13-dark-you")
        app.launchArguments = ["--widgets"]
        app.launch()
        sleep(3)
        capture("14-dark-widgets")
    }

    @MainActor
    func testWidgets() {
        let app = XCUIApplication()
        app.launchArguments = ["--widgets"]
        app.launch()
        let taken = NSPredicate(format: "label CONTAINS 'Taken at 8:02'")
        let found = app.descendants(matching: .any).matching(taken).firstMatch.waitForExistence(timeout: 40)
        capture("9-widgets")
        XCTAssertTrue(found, app.debugDescription)
    }

    /// The widget's button writes to the same place the app reads from.
    @MainActor
    func testWidgetButtonMarksToday() {
        let app = XCUIApplication()
        app.launchArguments = ["--widgets"]
        app.launch()
        let button = app.buttons["Took it"].firstMatch
        XCTAssertTrue(button.waitForExistence(timeout: 40), app.debugDescription)
        button.tap()
        sleep(3)
        app.terminate()

        app.launchArguments = []
        app.launch()
        XCTAssertTrue(app.buttons["Undo"].waitForExistence(timeout: 40))
        capture("10-from-widget")
        app.buttons["Undo"].tap()
        app.buttons["I haven't taken it. Undo"].firstMatch.tap()
        XCTAssertTrue(app.buttons["hold-to-pop"].waitForExistence(timeout: 20))
    }

    @MainActor
    func testBoxAndReminder() {
        let app = XCUIApplication()
        app.launch()
        app.tabBars.buttons["Refills"].tap()
        app.buttons["I got a new box"].tap()
        app.textFields["On the box"].tap()
        app.textFields["On the box"].typeText("7K21")
        app.textFields["MM/YYYY"].tap()
        app.textFields["MM/YYYY"].typeText("01/2020")
        app.buttons["Add"].tap()
        XCTAssertTrue(app.staticTexts["30"].waitForExistence(timeout: 20))
        XCTAssertTrue(app.staticTexts["7K21"].exists)
        capture("8-expired-box")

        app.tabBars.buttons["You"].tap()
        app.switches["daily-reminder"].switches.firstMatch.tap()
        let allow = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons["Allow"]
        if allow.waitForExistence(timeout: 20) { allow.tap() }
        XCTAssertTrue(app.staticTexts["Time"].waitForExistence(timeout: 20) || app.datePickers.firstMatch.exists)
        capture("9-reminder")
        app.terminate()

        app.launch()
        app.tabBars.buttons["Refills"].tap()
        XCTAssertTrue(app.staticTexts["30"].waitForExistence(timeout: 20))
        app.tabBars.buttons["You"].tap()
        app.swipeUp()
        app.buttons["Delete all data"].tap()
        app.buttons["Delete everything"].firstMatch.tap()
        app.tabBars.buttons["Refills"].tap()
        XCTAssertFalse(app.staticTexts["7K21"].exists)
    }

    /// A slow simulator can drop a long press, so it is tried again before the test gives up.
    @MainActor
    private func pop(_ app: XCUIApplication) -> Bool {
        for _ in 0..<3 {
            let button = app.buttons["hold-to-pop"]
            if button.waitForExistence(timeout: 20) { button.press(forDuration: 1.8) }
            if app.buttons["Undo"].waitForExistence(timeout: 15) { return true }
        }
        return false
    }

    @MainActor
    private func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
