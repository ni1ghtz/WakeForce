import XCTest

final class WakeForceUITests: XCTestCase {
    func launch(_ language: String = "en") -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["--uitesting", "-onboarded", "YES", "-language", language, "-appearance", "dark", "-AppleLanguages", "(\(language))", "-AppleLocale", language]
        app.launch(); return app
    }
    func testEditorAndCancellation() {
        let app = launch()
        app.buttons["addAlarm"].tap()
        XCTAssertTrue(app.textFields["alarmLabel"].waitForExistence(timeout: 5))
        app.textFields["alarmLabel"].tap(); app.textFields["alarmLabel"].typeText(" Morning")
        app.buttons["Cancel"].tap()
        XCTAssertTrue(app.buttons["addAlarm"].exists)
    }
    func testEmergencyCannotAccidentallyDismiss() {
        let app = launch(); app.tabBars.buttons["Settings"].tap(); app.buttons["Permissions & diagnostics"].tap()
        app.buttons["Test ringing screen"].tap()
        app.buttons["Emergency dismissal"].tap()
        XCTAssertFalse(app.buttons["Stop alarm"].isEnabled)
        app.textFields["emergencyText"].tap(); app.textFields["emergencyText"].typeText("STOP")
        XCTAssertTrue(app.buttons["Stop alarm"].isEnabled); app.buttons["Stop alarm"].tap()
        XCTAssertTrue(app.navigationBars["Diagnostics"].waitForExistence(timeout: 5))
    }
    func testArabicLaunch() {
        let app = launch("ar")
        XCTAssertTrue(app.buttons["addAlarm"].waitForExistence(timeout: 20))
        XCTAssertTrue(app.staticTexts["صباحك ملكك."].exists)
        let shot = XCTAttachment(screenshot: app.screenshot()); shot.name = "Arabic dashboard"; shot.lifetime = .keepAlways; add(shot)
    }
    func testSaveEditAndDeleteDisabledAlarm() {
        let app = launch(); app.buttons["addAlarm"].tap()
        let enabled = app.switches["Enabled"]
        // SwiftUI exposes a row-sized switch wrapper; tap the trailing thumb.
        enabled.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)).tap()
        XCTAssertEqual(enabled.value as? String, "0")
        app.buttons["saveAlarm"].tap()
        XCTAssertTrue(app.buttons["editAlarm"].waitForExistence(timeout: 5))
        app.buttons["editAlarm"].tap()
        XCTAssertTrue(app.textFields["alarmLabel"].waitForExistence(timeout: 5))
        app.buttons["Cancel"].tap()
        app.buttons["Delete alarm"].tap()
        app.buttons["Delete"].tap()
        XCTAssertTrue(app.staticTexts["Make room for a better morning"].waitForExistence(timeout: 5))
    }
    func testSoundLibraryHasInsistentSoundsAndImportControl() {
        let app = launch(); app.buttons["addAlarm"].tap()
        let soundLink = app.buttons["chooseAlarmSound"]
        for _ in 0..<7 { if soundLink.isHittable { break }; app.swipeUp() }
        soundLink.tap()
        XCTAssertTrue(app.buttons["sound-Siren"].waitForExistence(timeout: 5))
        app.buttons["sound-Reveille"].tap()
        XCTAssertTrue(app.buttons["importAudio"].exists)
        let shot = XCTAttachment(screenshot: app.screenshot()); shot.name = "Sound library"; shot.lifetime = .keepAlways; add(shot)
    }
}
