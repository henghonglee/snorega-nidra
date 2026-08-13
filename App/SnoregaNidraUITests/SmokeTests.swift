import XCTest

/// End-to-end phase walk on a simulator: launches with `-simulatedNight`
/// (scripted sensors, ~35 s virtual night) and rides the UI through
/// setup → nidra → monitoring → wake → morning summary.
final class SmokeTests: XCTestCase {
    @MainActor
    func testSnoreAnalyticsEntryPoint() throws {
        let app = XCUIApplication()
        app.launch()

        let insights = app.buttons["snoreInsights"]
        XCTAssertTrue(insights.waitForExistence(timeout: 10), "home screen should show snore insights")
        insights.tap()

        XCTAssertTrue(
            app.staticTexts["snoreAnalyticsTitle"].waitForExistence(timeout: 5),
            "snore analytics should open from home")

        app.buttons["snoreAnalyticsBack"].tap()
        XCTAssertTrue(insights.waitForExistence(timeout: 5), "back should return home")
    }

    @MainActor
    func testFullNightPhaseWalk() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-simulatedNight"]
        app.launch()

        // Home → setup.
        let begin = app.buttons["beginNight"]
        XCTAssertTrue(begin.waitForExistence(timeout: 10), "home screen should appear")
        begin.tap()

        // Setup → session (in-app nidra source is the default).
        let drift = app.buttons["driftOff"]
        XCTAssertTrue(drift.waitForExistence(timeout: 5), "setup screen should appear")
        app.buttons["source-inApp"].tap()
        drift.tap()

        // Nidra phase.
        XCTAssertTrue(
            app.staticTexts["nidraPhaseLabel"].waitForExistence(timeout: 5),
            "nidra phase should begin")

        // Sleep onset → monitoring (scripted at ~27 virtual minutes ≈ 2 s real).
        XCTAssertTrue(
            app.staticTexts["monitoringLabel"].waitForExistence(timeout: 30),
            "monitoring phase should follow sleep onset")

        // Wake window opens near the scripted night's end (≈ 35 s real).
        let wakeLabel = app.staticTexts["wakeLabel"]
        XCTAssertTrue(
            wakeLabel.waitForExistence(timeout: 90),
            "soft wake should start inside the wake window")

        // Dismiss the wake → morning summary with a saved score.
        app.buttons["imAwake"].tap()
        XCTAssertTrue(
            app.staticTexts["summaryTitle"].waitForExistence(timeout: 10),
            "morning summary should appear after acknowledging the wake")

        // Close the summary → back home.
        app.buttons["closeSummary"].tap()
        XCTAssertTrue(begin.waitForExistence(timeout: 10), "should return home")
    }
}
