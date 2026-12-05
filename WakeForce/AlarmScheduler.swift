import SwiftUI
import UserNotifications
import AlarmKit
import ActivityKit
import AppIntents

@available(iOS 26.0, *)
struct OpenWakeChallenge: LiveActivityIntent {
    static var title: LocalizedStringResource = "Open WakeForce"
    static var openAppWhenRun = true
    @Parameter(title: "Alarm ID") var alarmID: String
    init() { alarmID = "" }
    init(alarmID: String) { self.alarmID = alarmID }
    @MainActor func perform() async throws -> some IntentResult {
        UserDefaults.standard.set(alarmID, forKey: "WakeForce.openAlarm")
        NotificationCenter.default.post(name: .init("WakeForce.openAlarm"), object: nil)
        return .result()
    }
}

@available(iOS 26.0, *)
struct WakeMetadata: AlarmMetadata { var alarmID: String }

/// A persistent ledger prevents orphaning OS alarms after editing or relaunching.
@MainActor
final class AlarmScheduler {
    private let center = UNUserNotificationCenter.current()
    private let ledgerKey = "WakeForce.scheduleLedger"
    private var ledger: [String: [String]] {
        get { UserDefaults.standard.dictionary(forKey: ledgerKey) as? [String: [String]] ?? [:] }
        set { UserDefaults.standard.set(newValue, forKey: ledgerKey) }
    }
    var backend: String { if #available(iOS 26.0, *) { return "AlarmKit" }; return "UserNotifications" }
    func authorize() async throws {
        if #available(iOS 26.0, *) {
            guard try await AlarmManager.shared.requestAuthorization() == .authorized else { throw SchedulerError.permission }
        } else {
            guard try await center.requestAuthorization(options: [.alert, .sound, .badge]) else { throw SchedulerError.permission }
        }
    }
    func status() async -> String {
        if #available(iOS 26.0, *) {
            switch AlarmManager.shared.authorizationState {
            case .authorized: return WakeLocale.text("Allowed")
            case .denied: return WakeLocale.text("Denied")
            case .notDetermined: return WakeLocale.text("Not requested")
            @unknown default: return WakeLocale.text("Unknown")
            }
        }
        let settings = await center.notificationSettings()
        let allowed = settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional
        return WakeLocale.text(allowed ? "Allowed" : "Not allowed") + " · " + WakeLocale.text(settings.soundSetting == .enabled ? "Sound allowed" : "Sound disabled")
    }
    func scheduledCount() async throws -> Int {
        if #available(iOS 26.0, *) { return try AlarmManager.shared.alarms.count }
        return await center.pendingNotificationRequests().count
    }
    func cancel(_ id: UUID) throws {
        let ids = ledger[id.uuidString] ?? []
        guard !ids.isEmpty else { return }
        if #available(iOS 26.0, *) {
            let existing = Set(try AlarmManager.shared.alarms.map(\.id))
            for value in ids { if let uuid = UUID(uuidString: value), existing.contains(uuid) { try AlarmManager.shared.cancel(id: uuid) } }
        }
        center.removePendingNotificationRequests(withIdentifiers: ids)
        center.removeDeliveredNotifications(withIdentifiers: ids)
        var saved = ledger; saved.removeValue(forKey: id.uuidString); ledger = saved
    }
    func schedule(_ alarm: WakeAlarm) async throws {
        guard alarm.valid else { throw SchedulerError.invalid }
        if alarm.enabled, SoundFiles.url(for: alarm.sound) == nil { throw SoundImportError.missing }
        try cancel(alarm.id)
        guard alarm.enabled else { return }
        // Bound fallback requests to 60: leave headroom below the platform's pending limit.
        if #unavailable(iOS 26.0) {
            let pending = await center.pendingNotificationRequests()
            let cost = max(1, alarm.weekdays.count) * (alarm.backupMinutes > 0 ? 2 : 1)
            guard pending.count + cost <= 60 else { throw SchedulerError.capacity }
        }
        let offsets = [0]
        do {
            for offset in offsets {
                if #available(iOS 26.0, *) {
                    // Offset repeats use calendar arithmetic, including a weekday rollover.
                    let shifted = shiftedAlarm(alarm, minutes: offset)
                    let days: [Locale.Weekday] = [.sunday, .monday, .tuesday, .wednesday, .thursday, .friday, .saturday]
                    let schedule: Alarm.Schedule
                    if alarm.weekdays.isEmpty {
                        guard let date = alarm.nextDate()?.addingTimeInterval(Double(offset * 60)) else { throw SchedulerError.invalid }
                        schedule = .fixed(date)
                    } else {
                        schedule = .relative(.init(time: .init(hour: shifted.hour, minute: shifted.minute), repeats: .weekly(shifted.weekdays.sorted().map { days[$0 - 1] })))
                    }
                    try await native(alarm, schedule: schedule)
                } else {
                    if alarm.weekdays.isEmpty {
                        guard let date = alarm.nextDate()?.addingTimeInterval(Double(offset * 60)) else { throw SchedulerError.invalid }
                        try await notification(alarm, date: date)
                    } else {
                        let shifted = shiftedAlarm(alarm, minutes: offset)
                        for day in shifted.weekdays.sorted() {
                            let components = DateComponents(hour: shifted.hour, minute: shifted.minute, weekday: day)
                            try await notification(alarm, trigger: UNCalendarNotificationTrigger(dateMatching: components, repeats: true))
                        }
                    }
                }
            }
            // A backup belongs to the next occurrence only, so completion can cancel
            // today's backup without accidentally reinstalling it as a weekly repeat.
            if alarm.backupMinutes > 0, let next = alarm.nextDate() {
                try await oneShot(alarm, date: next.addingTimeInterval(Double(alarm.backupMinutes * 60)))
            }
        } catch { try? cancel(alarm.id); throw error }
    }
    func oneShot(_ alarm: WakeAlarm, date: Date) async throws {
        if #available(iOS 26.0, *) { try await native(alarm, schedule: .fixed(date)) }
        else {
            guard await center.pendingNotificationRequests().count < 60 else { throw SchedulerError.capacity }
            try await notification(alarm, date: date)
        }
    }
    private func reserve(_ alarm: WakeAlarm) -> UUID {
        let id = UUID(); var saved = ledger
        saved[alarm.id.uuidString, default: []].append(id.uuidString); ledger = saved
        return id
    }
    @available(iOS 26.0, *)
    private func native(_ alarm: WakeAlarm, schedule: Alarm.Schedule) async throws {
        let id = reserve(alarm)
        // The original 26.0 initializer remains supported in newer SDKs (deprecated only).
        let alert = AlarmPresentation.Alert(title: LocalizedStringResource(stringLiteral: alarm.label), stopButton: AlarmButton(text: "Stop", textColor: .white, systemImageName: "stop.fill"), secondaryButton: AlarmButton(text: "Open WakeForce", textColor: .white, systemImageName: "arrow.up.forward.app"), secondaryButtonBehavior: .custom)
        let attributes = AlarmAttributes(presentation: AlarmPresentation(alert: alert), metadata: WakeMetadata(alarmID: alarm.id.uuidString), tintColor: Color.orange)
        let configuration = AlarmManager.AlarmConfiguration<WakeMetadata>.alarm(schedule: schedule, attributes: attributes, secondaryIntent: OpenWakeChallenge(alarmID: alarm.id.uuidString), sound: .named(alarm.sound + ".wav"))
        _ = try await AlarmManager.shared.schedule(id: id, configuration: configuration)
    }
    private func notification(_ alarm: WakeAlarm, date: Date) async throws {
        try await notification(alarm, trigger: UNTimeIntervalNotificationTrigger(timeInterval: max(1, date.timeIntervalSinceNow), repeats: false))
    }
    private func notification(_ alarm: WakeAlarm, trigger: UNNotificationTrigger) async throws {
        let id = reserve(alarm)
        let content = UNMutableNotificationContent()
        content.title = alarm.label; content.body = WakeLocale.text("Open WakeForce to complete your challenge.")
        content.sound = UNNotificationSound(named: UNNotificationSoundName(alarm.sound + ".wav"))
        content.userInfo = ["alarmID": alarm.id.uuidString]
        try await center.add(UNNotificationRequest(identifier: id.uuidString, content: content, trigger: trigger))
    }
    func alarmID(for systemID: UUID) -> UUID? {
        ledger.first(where: { $0.value.contains(systemID.uuidString) }).flatMap { UUID(uuidString: $0.key) }
    }
    func observe(_ action: @escaping (UUID) -> Void) async {
        if #available(iOS 26.0, *) {
            for await alarms in AlarmManager.shared.alarmUpdates {
                for alarm in alarms where alarm.state == .alerting {
                    if let id = alarmID(for: alarm.id) { action(id) }
                }
            }
        }
    }
    func shiftedAlarm(_ alarm: WakeAlarm, minutes: Int) -> WakeAlarm {
        var result = alarm
        let total = alarm.hour * 60 + alarm.minute + minutes
        result.hour = (total / 60) % 24; result.minute = total % 60
        if total >= 1440 { result.weekdays = Set(alarm.weekdays.map { $0 % 7 + 1 }) }
        return result
    }
}
enum SchedulerError: LocalizedError {
    case permission, invalid, capacity
    var errorDescription: String? {
        switch self {
        case .permission: WakeLocale.text("Alarm permission is required. Open Settings to allow alarms.")
        case .invalid: WakeLocale.text("Check the alarm settings and QR target.")
        case .capacity: WakeLocale.text("Too many scheduled notifications. Reduce repeats or backup alarms.")
        }
    }
}
