import SwiftUI
import UserNotifications
import AVFoundation
import AudioToolbox

@MainActor
final class AppStore: ObservableObject {
    @Published var data = AppData()
    @Published var ringing: WakeAlarm?
    @Published var error: String?
    @Published var busy = false
    @Published var permission = ""
    let scheduler = AlarmScheduler()
    let audio = AlarmAudio()
    private var lastTick = Date.now
    private var handled: [UUID: Date] = [:]
    private var snoozedUntil: [UUID: Date] = [:]
    private var storageReadable = true
    init() {
        do { data = try DataFile.read() }
        catch { storageReadable = false; self.error = WakeLocale.text("Saved data could not be read. The original file has been preserved. Restore a backup before saving changes.") }
        if ProcessInfo.processInfo.arguments.contains("--uitesting") { data = AppData() }
    }
    func persist() throws {
        guard storageReadable else { throw CocoaError(.fileReadCorruptFile) }
        if !ProcessInfo.processInfo.arguments.contains("--uitesting") { try DataFile.write(data) }
    }
    func report(_ operation: () throws -> Void) { do { try operation() } catch { self.error = error.localizedDescription } }
    func refreshPermission() async { permission = await scheduler.status() }
    func openPendingAlarm() {
        guard let value = UserDefaults.standard.string(forKey: "WakeForce.openAlarm"), let id = UUID(uuidString: value) else { return }
        UserDefaults.standard.removeObject(forKey: "WakeForce.openAlarm"); ring(id: id)
    }
    func authorize() async {
        do { try await scheduler.authorize() } catch { self.error = error.localizedDescription }
        await refreshPermission()
    }
    func save(_ alarm: WakeAlarm) async -> Bool {
        guard !busy else { return false }; busy = true; defer { busy = false }
        let previous = data.alarms.first { $0.id == alarm.id }
        do {
            if alarm.enabled { try await scheduler.authorize() }
            try await scheduler.schedule(alarm)
            let old = data
            data.alarms.removeAll { $0.id == alarm.id }; data.alarms.append(alarm)
            if data.pendingConfirmation == alarm.id { data.pendingConfirmation = nil; data.confirmationDate = nil }
            do { try persist() } catch { data = old; throw error }
            snoozedUntil.removeValue(forKey: alarm.id)
            return true
        } catch {
            if let previous { try? await scheduler.schedule(previous) } else { try? scheduler.cancel(alarm.id) }
            self.error = error.localizedDescription; return false
        }
    }
    func delete(_ alarm: WakeAlarm) async {
        guard !busy else { return }; busy = true; defer { busy = false }
        do {
            try scheduler.cancel(alarm.id)
            let old = data; data.alarms.removeAll { $0.id == alarm.id }
            if data.pendingConfirmation == alarm.id { data.pendingConfirmation = nil; data.confirmationDate = nil }
            do { try persist() } catch { data = old; try? await scheduler.schedule(alarm); throw error }
            snoozedUntil.removeValue(forKey: alarm.id)
        } catch { self.error = error.localizedDescription }
    }
    func ring(id: UUID) {
        guard ringing == nil, let alarm = data.alarms.first(where: { $0.id == id }) else { return }
        handled[id] = .now
        ringing = alarm
        data.events.append(WakeEvent(alarmID: id, started: .now, outcome: "ringing"))
        if data.events.count > 2000 { data.events.removeFirst(data.events.count - 2000) }
        report { try persist() }; if let message = audio.start(alarm) { error = message }
        UIApplication.shared.isIdleTimerDisabled = true
    }
    func tick() {
        let now = Date.now
        // No reconstruction of missed alarms after suspension. OS alarms are responsible there.
        if now.timeIntervalSince(lastTick) < 5 {
            for alarm in data.alarms where alarm.enabled {
                if let until = snoozedUntil[alarm.id] {
                    if until <= now { snoozedUntil.removeValue(forKey: alarm.id); ring(id: alarm.id) }
                    continue
                }
                if let next = alarm.nextDate(after: lastTick), next <= now,
                   now.timeIntervalSince(handled[alarm.id] ?? .distantPast) > 60 { ring(id: alarm.id) }
            }
        }
        if let date = data.confirmationDate, date <= now, let id = data.pendingConfirmation { ring(id: id) }
        lastTick = now
    }
    func snooze() async {
        guard let alarm = ringing, !alarm.strict, !busy else { return }
        // Diagnostics never creates OS requests or changes real wake history.
        guard data.alarms.contains(where: { $0.id == alarm.id }) else { closeRinging(); return }
        busy = true; defer { busy = false }
        do {
            let date = Date.now.addingTimeInterval(Double(alarm.snoozeMinutes * 60))
            // Cancel current presentation and restore normal repeating schedule plus snooze.
            try scheduler.cancel(alarm.id)
            if !alarm.weekdays.isEmpty { try await scheduler.schedule(alarm) }
            try await scheduler.oneShot(alarm, date: date)
            snoozedUntil[alarm.id] = date
            if data.pendingConfirmation == alarm.id { data.confirmationDate = date }
            finishEvent("snoozed"); closeRinging()
        } catch { self.error = error.localizedDescription }
    }
    func complete(emergency: Bool = false) async {
        guard let alarm = ringing, !busy else { return }
        guard data.alarms.contains(where: { $0.id == alarm.id }) else { closeRinging(); return }
        busy = true; defer { busy = false }
        do {
            let completingConfirmation = data.pendingConfirmation == alarm.id
            try scheduler.cancel(alarm.id)
            if !alarm.weekdays.isEmpty { try await scheduler.schedule(alarm) }
            if let index = data.alarms.firstIndex(where: { $0.id == alarm.id }), alarm.weekdays.isEmpty { data.alarms[index].enabled = false }
            if completingConfirmation { data.pendingConfirmation = nil; data.confirmationDate = nil }
            if alarm.confirmationMinutes > 0 && !emergency && !completingConfirmation {
                let date = Date.now.addingTimeInterval(Double(alarm.confirmationMinutes * 60))
                try await scheduler.oneShot(alarm, date: date)
                data.pendingConfirmation = alarm.id; data.confirmationDate = date
            }
            finishEvent(emergency ? "emergency" : "completed")
            if let bedtime = data.bedtime {
                let hours = Date.now.timeIntervalSince(bedtime) / 3600
                if (0...24).contains(hours) { data.sleepHours.append(hours); data.sleepHours = Array(data.sleepHours.suffix(365)) }
                data.bedtime = nil
            }
            try persist(); closeRinging()
        } catch { self.error = error.localizedDescription }
    }
    func confirmAwake() async {
        guard let id = data.pendingConfirmation, let alarm = data.alarms.first(where: { $0.id == id }), !busy else { return }
        busy = true; defer { busy = false }
        do {
            try scheduler.cancel(id)
            if !alarm.weekdays.isEmpty { try await scheduler.schedule(alarm) }
            data.pendingConfirmation = nil; data.confirmationDate = nil; try persist()
        } catch { self.error = error.localizedDescription }
    }
    private func finishEvent(_ outcome: String) {
        if let id = ringing?.id, let index = data.events.lastIndex(where: { $0.alarmID == id && $0.outcome == "ringing" }) {
            data.events[index].ended = .now; data.events[index].outcome = outcome
        }
        report { try persist() }
    }
    private func closeRinging() { audio.stop(); ringing = nil; UIApplication.shared.isIdleTimerDisabled = false }
    func setBedtime() { data.bedtime = data.bedtime == nil ? .now : nil; report { try persist() } }
}

@MainActor
final class AlarmAudio {
    private var player: AVAudioPlayer?
    private var timer: Timer?
    @discardableResult func start(_ alarm: WakeAlarm, preview: Bool = false) -> String? {
        stop()
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default, options: [.duckOthers])
            try session.setActive(true)
            guard let url = Bundle.main.url(forResource: alarm.sound, withExtension: "wav") else { throw CocoaError(.fileNoSuchFile) }
            player = try AVAudioPlayer(contentsOf: url)
            player?.numberOfLoops = preview ? 0 : -1
            player?.volume = preview ? 0.15 : (alarm.escalating ? 0.15 : 0.7)
            player?.play()
            var elapsed = 0
            timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
                Task { @MainActor in
                    guard let self else { return }; elapsed += 1
                    if preview { if elapsed >= 4 { self.stop() }; return }
                    if alarm.escalating { self.player?.volume = min(0.7, 0.15 + Float(elapsed) / 100) }
                    if alarm.vibration && elapsed % 2 == 0 { AudioServicesPlaySystemSound(kSystemSoundID_Vibrate) }
                }
            }
            return nil
        } catch { stop(); return error.localizedDescription }
    }
    func stop() { timer?.invalidate(); timer = nil; player?.stop(); player = nil; try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation) }
}

final class NotificationBridge: NSObject, UNUserNotificationCenterDelegate {
    var onAlarm: ((UUID) -> Void)?
    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse, withCompletionHandler completionHandler: @escaping () -> Void) {
        if let value = response.notification.request.content.userInfo["alarmID"] as? String, let id = UUID(uuidString: value) {
            DispatchQueue.main.async { self.onAlarm?(id) }
        }; completionHandler()
    }
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification, withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        if let value = notification.request.content.userInfo["alarmID"] as? String, let id = UUID(uuidString: value) { DispatchQueue.main.async { self.onAlarm?(id) } }
        completionHandler([.banner, .sound])
    }
}
