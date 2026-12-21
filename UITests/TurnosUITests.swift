import XCTest

final class TurnosUITests: XCTestCase {
    override func setUpWithError() throws { continueAfterFailure = false }
    func testStartsWithoutPrivateData() {
        let app = start("-blank-calendar")
        XCTAssertTrue(app.buttons["import-calendar"].waitForExistence(timeout: 10))
        snapshot("01-Importar")
    }
    func testMonthTeamAndQuickEditing() {
        let app = start()
        XCTAssertTrue(app.buttons["day-2027-01-04"].waitForExistence(timeout: 10))
        snapshot("02-Calendario")
        app.buttons["month-forward"].tap()
        XCTAssertTrue(app.buttons["day-2027-02-04"].waitForExistence(timeout: 5))
        app.buttons["month-back"].tap()
        let team = app.buttons["team-toggle"]
        XCTAssertTrue(team.exists)
        if (team.value as? String) != "Sí" { team.tap() }
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "Blanca")).firstMatch.waitForExistence(timeout: 5))
        snapshot("03-Companeras")
        let day = app.buttons["day-2027-01-04"]
        day.tap()
        XCTAssertTrue(app.staticTexts["Ana"].waitForExistence(timeout: 8))
        XCTAssertFalse(app.buttons["shift-V"].exists)
        XCTAssertFalse(app.buttons["Restaurar"].exists)
        snapshot("04-Editar")
        app.buttons["shift-T"].tap()
        XCTAssertTrue(day.waitForExistence(timeout: 5))
        XCTAssertTrue(day.label.contains("Tarde"))
        XCTAssertEqual(day.value as? String, "Editado")
    }
    func testSummaryAndHolidayEditor() {
        let app = start()
        switchToSummary(app)
        XCTAssertTrue(app.staticTexts["Horas previstas"].waitForExistence(timeout: 8))
        app.buttons["Todo 2027"].tap()
        snapshot("05-Resumen")
        let holidays = app.descendants(matching: .any).matching(identifier: "holidays").firstMatch
        for _ in 0..<3 where !holidays.isHittable { app.swipeUp() }
        XCTAssertTrue(holidays.exists)
        holidays.tap()
        let first = app.buttons["holiday-2027-01-01"]
        if !first.isHittable {
            let from = app.coordinate(withNormalizedOffset: CGVector(dx: 0.55, dy: 0.76))
            let to = app.coordinate(withNormalizedOffset: CGVector(dx: 0.55, dy: 0.54))
            from.press(forDuration: 0.05, thenDragTo: to)
        }
        XCTAssertTrue(first.waitForExistence(timeout: 5), app.debugDescription)
        first.tap()
        XCTAssertTrue(app.buttons["shift-W"].waitForExistence(timeout: 8))
        snapshot("07-Festivos")
        app.buttons["shift-W"].tap()
        let worked = first.staticTexts["Trabajo"]
        XCTAssertTrue(worked.waitForExistence(timeout: 5) || first.label.contains("Trabajo"))
    }
    func testDarkModeAndExportEntry() {
        let app = start()
        switchToSummary(app)
        let dark = app.switches["dark-mode"]
        for _ in 0..<3 where !dark.isHittable { app.swipeUp() }
        XCTAssertTrue(dark.exists)
        if (dark.value as? String) == "0" {
            dark.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)).tap()
        }
        let enabled = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", "1"), object: dark)
        XCTAssertEqual(XCTWaiter.wait(for: [enabled], timeout: 6), .completed)
        let export = app.buttons["export-calendar"]
        for _ in 0..<3 where !export.isHittable { app.swipeUp() }
        XCTAssertTrue(export.exists)
        snapshot("06-Resumen-oscuro")
        export.tap()
        let filename = app.textFields.firstMatch
        XCTAssertTrue(filename.waitForExistence(timeout: 10) || app.buttons["Cancelar"].exists || app.buttons["Cancel"].exists)
    }
    func testPersistsEditsAcrossLaunches() {
        let app = start("-persistence-calendar", extra: ["-reset-persistence-calendar"])
        let day = app.buttons["day-2027-01-04"]
        XCTAssertTrue(day.waitForExistence(timeout: 10))
        day.tap()
        app.buttons["shift-T"].tap()
        app.terminate()
        app.launchArguments = ["-persistence-calendar", "-january-preview"]
        app.launch()
        XCTAssertTrue(day.waitForExistence(timeout: 10))
        XCTAssertTrue(day.label.contains("Tarde"))
        XCTAssertEqual(day.value as? String, "Editado")
    }
    private func start(_ argument: String = "-synthetic-calendar", extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = [argument, "-january-preview", "-reset-ui-settings"] + extra
        app.launch()
        return app
    }
    private func switchToSummary(_ app: XCUIApplication) {
        let summary = app.tabBars.buttons["Resumen"]
        XCTAssertTrue(summary.waitForExistence(timeout: 10))
        summary.tap()
    }
    private func snapshot(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
