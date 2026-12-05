import Foundation

enum WakeLocale {
    static var current: Locale {
        let preference = UserDefaults.standard.string(forKey: "language") ?? "system"
        return preference == "system" ? .current : Locale(identifier: preference)
    }
    static var calendar: Calendar { var value = Calendar.current; value.locale = current; return value }
    static func text(_ key: String) -> String {
        let language = UserDefaults.standard.string(forKey: "language") ?? "system"
        let bundle = language == "system" ? Bundle.main : Bundle.main.path(forResource: language, ofType: "lproj").flatMap(Bundle.init(path:)) ?? .main
        return bundle.localizedString(forKey: key, value: key, table: nil)
    }
}

enum ChallengeKind: String, Codable, CaseIterable, Identifiable {
    case math, shake, memory, qr
    var id: String { rawValue }
    var symbol: String { switch self { case .math: "function"; case .shake: "iphone.radiowaves.left.and.right"; case .memory: "square.grid.3x3"; case .qr: "qrcode.viewfinder" } }
}
enum Difficulty: String, Codable, CaseIterable { case easy, medium, hard }
struct WakeAlarm: Codable, Identifiable, Equatable {
    var id = UUID()
    var hour = 7
    var minute = 0
    var label = "WakeForce"
    var enabled = true
    /// Calendar weekdays: Sunday = 1.
    var weekdays: Set<Int> = []
    var snoozeMinutes = 5
    var challenge: ChallengeKind = .math
    var difficulty: Difficulty = .medium
    var questions = 3
    var strict = false
    var confirmationMinutes = 5
    var backupMinutes = 10
    var sound = "Ignition"
    var vibration = true
    var escalating = true
    var qrValue = ""
    var valid: Bool {
        (0...23).contains(hour) && (0...59).contains(minute) && (1...20).contains(questions)
        && (1...30).contains(snoozeMinutes) && (0...30).contains(confirmationMinutes)
        && (0...30).contains(backupMinutes) && weekdays.allSatisfy { (1...7).contains($0) }
        && (challenge != .qr || !qrValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
    }
    func nextDate(after date: Date = .now, calendar: Calendar = .current) -> Date? {
        let days = weekdays.isEmpty ? Array(1...7) : Array(weekdays)
        return days.compactMap { day in
            calendar.nextDate(after: date, matching: DateComponents(hour: hour, minute: minute, weekday: day), matchingPolicy: .nextTime, repeatedTimePolicy: .first)
        }.min()
    }
    var timeText: String {
        let date = Calendar.current.date(from: DateComponents(hour: hour, minute: minute)) ?? .now
        return date.formatted(Date.FormatStyle(date: .omitted, time: .shortened).locale(WakeLocale.current))
    }
}
struct WakeEvent: Codable, Identifiable {
    var id = UUID()
    var alarmID: UUID
    var started: Date
    var ended: Date?
    var outcome: String
    var snoozes = 0
}
struct AppData: Codable {
    var version = 1
    var alarms: [WakeAlarm] = []
    var events: [WakeEvent] = []
    var bedtime: Date?
    var sleepHours: [Double] = []
    var pendingConfirmation: UUID?
    var confirmationDate: Date?
}
struct Equation: Equatable {
    let text: String
    let answer: Int
    static func random(_ difficulty: Difficulty) -> Self {
        let range = difficulty == .easy ? 2...12 : 12...60
        let a = Int.random(in: range), b = Int.random(in: range)
        if difficulty == .hard {
            let c = Int.random(in: 2...9)
            return Self(text: "(\(a) + \(b)) × \(c)", answer: (a + b) * c)
        }
        if Bool.random() { return Self(text: "\(a) + \(b)", answer: a + b) }
        return Self(text: "\(max(a,b)) − \(min(a,b))", answer: abs(a-b))
    }
}
enum DataFile {
    static var url: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("WakeForce/state.json")
    }
    static func read(from url: URL = url) throws -> AppData {
        guard FileManager.default.fileExists(atPath: url.path) else { return AppData() }
        let data = try JSONDecoder().decode(AppData.self, from: Data(contentsOf: url))
        guard data.version == 1, data.alarms.allSatisfy(\.valid) else { throw CocoaError(.fileReadCorruptFile) }
        return data
    }
    static func write(_ value: AppData, to url: URL = url) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(value).write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }
}
