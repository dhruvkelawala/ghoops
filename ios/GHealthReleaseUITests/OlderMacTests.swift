import XCTest

final class OlderMacTests: XCTestCase {
    @MainActor
    func testOlderMacKeepsLayoutAndUsualValuesWithoutComparisonMarks() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()
        let monitor = app.buttons["monitor-health-link"]
        XCTAssertTrue(monitor.waitForExistence(timeout: 15))
        XCTAssertTrue(monitor.label.contains("outside range"), monitor.label)
        let hrv = app.buttons["tile-hrv"]
        XCTAssertTrue(hrv.exists)
        XCTAssertTrue(hrv.label.contains(", versus prior 30 days average "), hrv.label)
        XCTAssertTrue(app.buttons["recovery-link"].exists)
        XCTAssertTrue(app.buttons["strain-link"].exists)

        monitor.tap()
        let status = app.descendants(matching: .any)["health-status"]
        XCTAssertTrue(status.waitForExistence(timeout: 5))
        XCTAssertTrue(status.label.hasPrefix("OUTSIDE RANGE"), status.label)
        let weeklyHRV = app.buttons["vital-hrv_trend"]
        XCTAssertTrue(weeklyHRV.waitForExistence(timeout: 5))
        weeklyHRV.tap()
        let summary = app.staticTexts["Your 7-day HRV average is within your usual range. 6 of 7 days have data."]
        XCTAssertTrue(summary.waitForExistence(timeout: 5))
        app.buttons["back-button"].tap()

        app.buttons["tab-home"].tap()
        app.buttons["sleep-link"].tap()
        app.buttons["info-button"].tap()
        XCTAssertTrue(app.buttons["sheet-close"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["OVERNIGHT HRV"].exists)
        XCTAssertFalse(app.staticTexts["SLEEPING HEART RATE"].exists)
        XCTAssertFalse(app.staticTexts["BLOOD OXYGEN"].exists)
        app.terminate()
    }

    /// effort-rating-spec.md R5: the HOW HARD IT FELT row and its meter sheet ship in Release.
    @MainActor
    func testEffortRatingRowShipsInRelease() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()
        let link = app.buttons["workout-link-7000000000000000002"]
        XCTAssertTrue(link.waitForExistence(timeout: 15))
        link.tap()
        let row = app.buttons["workout-rating-row"]
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        XCTAssertEqual(row.label, "How hard it felt, not rated")
        row.tap()
        XCTAssertTrue(app.descendants(matching: .any)["rating-meter"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["rating-save"].exists)
        app.buttons["rating-close"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["rating-sheet"].waitForNonExistence(timeout: 5))
        app.terminate()
    }

    /// journal-redesign-spec §9 (JM3): the Journal button and Moons sheet ship in Release; the Home card is gone.
    @MainActor
    func testJournalMoonsShipInRelease() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()
        let button = app.buttons["journal-button"]
        XCTAssertTrue(button.waitForExistence(timeout: 15))
        XCTAssertFalse(app.descendants(matching: .any)["journal-card"].exists)
        button.tap()
        XCTAssertTrue(app.descendants(matching: .any)["journal-sheet"].waitForExistence(timeout: 5))
        app.buttons["sheet-close"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["journal-sheet"].waitForNonExistence(timeout: 5))
        app.terminate()
    }
}
