import XCTest
@testable import WakeForce

final class WakeForceTests: XCTestCase {
    var calendar: Calendar { var value = Calendar(identifier: .gregorian); value.timeZone = TimeZone(identifier: "America/New_York")!; return value }
    func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 0, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
    }
    func testOneTimeRollsToTomorrow() {
        var alarm = WakeAlarm(); alarm.hour = 7
        XCTAssertEqual(alarm.nextDate(after: date(2026, 12, 5, 8), calendar: calendar), date(2026, 12, 6, 7))
    }
    func testWeeklyChoosesNextMatchingWeekday() {
        var alarm = WakeAlarm(); alarm.hour = 7; alarm.weekdays = [2, 4]
        XCTAssertEqual(alarm.nextDate(after: date(2026, 12, 7, 8), calendar: calendar), date(2026, 12, 9, 7))
    }
    func testDSTGapStillReturnsFutureDate() {
        var alarm = WakeAlarm(); alarm.hour = 2; alarm.minute = 30
        let next = alarm.nextDate(after: date(2026, 3, 8), calendar: calendar)!
        XCTAssertGreaterThan(next, date(2026, 3, 8)); XCTAssertEqual(calendar.component(.day, from: next), 8)
    }
    func testBoundsAndQRValidation() {
        var alarm = WakeAlarm(); XCTAssertTrue(alarm.valid)
        alarm.questions = 20; XCTAssertTrue(alarm.valid)
        alarm.questions = 21; XCTAssertFalse(alarm.valid)
        alarm.questions = 1; alarm.challenge = .qr; XCTAssertFalse(alarm.valid)
        alarm.qrValue = "wakeforce:kitchen"; XCTAssertTrue(alarm.valid)
        alarm.weekdays = [8]; XCTAssertFalse(alarm.valid)
    }
    func testEquationsHaveCorrectAnswersAndVary() {
        for difficulty in Difficulty.allCases {
            var unique = Set<String>()
            for _ in 0..<200 {
                let equation = Equation.random(difficulty); unique.insert(equation.text)
                let numbers = equation.text.components(separatedBy: CharacterSet.decimalDigits.inverted).compactMap(Int.init)
                let expected = difficulty == .hard ? (numbers[0] + numbers[1]) * numbers[2] : (equation.text.contains("−") ? numbers[0] - numbers[1] : numbers[0] + numbers[1])
                XCTAssertEqual(equation.answer, expected)
            }
            XCTAssertGreaterThan(unique.count, 10)
        }
    }
    func testPersistenceRoundTripAndCorruption() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("state.json")
        var data = AppData(); data.alarms = [WakeAlarm()]; data.pendingConfirmation = data.alarms[0].id; data.confirmationDate = .now
        try DataFile.write(data, to: url)
        XCTAssertEqual(try DataFile.read(from: url).alarms, data.alarms)
        XCTAssertEqual(try DataFile.read(from: url).pendingConfirmation, data.pendingConfirmation)
        try Data("corrupt".utf8).write(to: url)
        XCTAssertThrowsError(try DataFile.read(from: url))
    }
    @MainActor func testBackupCrossesMidnightAndWeekBoundary() {
        var alarm = WakeAlarm(); alarm.hour = 23; alarm.minute = 55; alarm.weekdays = [7]
        let shifted = AlarmScheduler().shiftedAlarm(alarm, minutes: 10)
        XCTAssertEqual(shifted.hour, 0); XCTAssertEqual(shifted.minute, 5); XCTAssertEqual(shifted.weekdays, [1])
    }
}
