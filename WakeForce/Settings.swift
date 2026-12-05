import SwiftUI
import Charts
import AVFoundation
import UserNotifications

struct StatisticsView: View {
    @EnvironmentObject var store: AppStore
    var completed: [WakeEvent] { store.data.events.filter { $0.outcome == "completed" } }
    var body: some View {
        NavigationStack {
            List {
                Section("Your mornings") {
                    LabeledContent("Challenges completed", value: "\(completed.count)")
                    LabeledContent("Snoozes", value: "\(store.data.events.filter { $0.outcome == "snoozed" }.count)")
                    LabeledContent("Emergency dismissals", value: "\(store.data.events.filter { $0.outcome == "emergency" }.count)")
                    if !completed.isEmpty {
                        let times = completed.compactMap { event in event.ended.map { $0.timeIntervalSince(event.started) } }
                        LabeledContent("Average challenge time", value: Duration.seconds(times.reduce(0,+) / Double(max(1, times.count))).formatted(.time(pattern: .minuteSecond)))
                    }
                }
                Section("Sleep log") {
                    if store.data.sleepHours.isEmpty { Text("Start a sleep log on the Alarms tab. Complete a morning challenge to record its duration.").foregroundStyle(.secondary) }
                    else {
                        Chart(Array(store.data.sleepHours.suffix(14).enumerated()), id: \.offset) { item in
                            BarMark(x: .value("Session", item.offset + 1), y: .value("Hours", item.element)).foregroundStyle(.orange.gradient)
                        }.frame(height: 200).accessibilityLabel("Recent sleep duration in hours")
                        let average = store.data.sleepHours.reduce(0,+) / Double(store.data.sleepHours.count)
                        LabeledContent("Average hours", value: average.formatted(.number.precision(.fractionLength(1))))
                    }
                    Text("Manual estimates only. No HealthKit data or automatic sleep detection.").font(.footnote).foregroundStyle(.secondary)
                }
                Section("Recent activity") {
                    if store.data.events.isEmpty { Text("Your wake history will appear here.").foregroundStyle(.secondary) }
                    ForEach(store.data.events.suffix(30).reversed()) { event in
                        HStack { VStack(alignment: .leading) { Text(LocalizedStringKey(event.outcome)); Text(event.started, format: .dateTime.month().day().hour().minute()).font(.caption).foregroundStyle(.secondary) }; Spacer(); Image(systemName: event.outcome == "completed" ? "checkmark.circle.fill" : "clock").foregroundStyle(.orange) }
                    }
                }
            }.navigationTitle("Insights")
        }
    }
}

struct SettingsView: View {
    @AppStorage("language") private var language = "system"
    @AppStorage("appearance") private var appearance = "dark"
    @AppStorage("onboarded") private var onboarded = true
    var body: some View {
        NavigationStack {
            Form {
                Section("Personalize") {
                    Picker("Language", selection: $language) { Text("System").tag("system"); Text("English").tag("en"); Text("العربية").tag("ar") }
                    Picker("Appearance", selection: $appearance) { Text("System").tag("system"); Text("Dark").tag("dark"); Text("Light").tag("light") }
                }
                Section("Reliability") {
                    NavigationLink("Permissions & diagnostics") { DiagnosticsView() }
                    NavigationLink("Limits & hearing safety") { SafetyView() }
                    Button("Review onboarding") { onboarded = false }
                }
                Section("Private by design") {
                    Text("Alarms, QR targets and statistics stay on your device. No account, ads, subscriptions or network service. iOS device backups may include your local app data.")
                    Text("WakeForce 1.1").foregroundStyle(.secondary)
                }
            }.navigationTitle("Settings")
        }
    }
}

struct DiagnosticsView: View {
    @EnvironmentObject var store: AppStore
    @State private var camera = ""
    @State private var pending = 0
    @State private var scheduled = 0
    var body: some View {
        List {
            Section("Status") {
                LabeledContent("Alarm backend", value: store.scheduler.backend)
                LabeledContent("Authorization", value: store.permission)
                LabeledContent("Camera", value: camera)
                LabeledContent("Pending notifications", value: "\(pending)")
                LabeledContent("Scheduled system alarms", value: "\(scheduled)")
                LabeledContent("Device media volume", value: AVAudioSession.sharedInstance().outputVolume.formatted(.percent))
                Text("Media volume is not the system alarm volume. WakeForce cannot read Focus, silent switch state, or all system alarm settings.").font(.footnote).foregroundStyle(.secondary)
            }
            Section {
                Button("Request alarm permission") { Task { await store.authorize() } }
                Button("Open Settings") { if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) } }
                Button("Refresh diagnostics") { Task { await refresh() } }
                Button("Test ringing screen") { var sample = WakeAlarm(); sample.label = WakeLocale.text("Test alarm"); sample.confirmationMinutes = 0; sample.backupMinutes = 0; sample.strict = false; sample.questions = 1; store.ringing = sample; store.audio.start(sample) }
                Text("Test mode creates no system alarm. Use a real alarm a few minutes ahead to test Lock Screen delivery on your iPhone.").font(.footnote)
            }
        }.navigationTitle("Diagnostics").task { await refresh() }
    }
    private func refresh() async {
        await store.refreshPermission()
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: camera = WakeLocale.text("Allowed")
        case .denied: camera = WakeLocale.text("Denied")
        case .notDetermined: camera = WakeLocale.text("Not requested")
        case .restricted: camera = WakeLocale.text("Restricted")
        @unknown default: camera = WakeLocale.text("Unknown")
        }
        do { scheduled = try await store.scheduler.scheduledCount() } catch { store.error = error.localizedDescription }
        pending = await UNUserNotificationCenter.current().pendingNotificationRequests().count
    }
}

struct SafetyView: View {
    var body: some View {
        List {
            Section("System controls") {
                Text("iOS 26+ AlarmKit can alert through Focus and silent mode when authorized. iOS retains its own stop control. WakeForce cannot force a challenge before that control stops the system alert.")
                Text("On older iOS, notifications are brief alerts, not continuous alarms. Focus, silent mode, notification permissions, sound settings and system limits can prevent audible delivery. No critical-alert entitlement is used.")
                Text("Force-quitting or suspending WakeForce stops in-app audio, motion challenges and timers. Previously accepted system alarms and local notifications are system-managed; always test your exact iOS version and device. An app cannot prevent uninstalling, shutdown, permission revocation or system dismissal.")
            }
            Section("Volume & movement") {
                Text("WakeForce never changes system volume. Foreground audio gradually increases its own gain only, up to 70%. Actual loudness depends on device volume and audio routing. Bluetooth and headphones can change where sound plays.")
                Text("Preview uses 15% app gain and stops after 4 seconds. Remove headphones, keep the phone away from your ears and start with low device volume. Stop immediately if sound causes discomfort. Do not rely on a phone alarm for safety-critical needs.")
                Text("Shake gently with a secure grip. If movement, vision, hearing or camera access is difficult, choose another challenge or use emergency dismissal.")
            }
            Section("Scheduling") {
                Text("Repeats follow the device calendar and local time. Recheck alarms after travel, daylight-saving changes, restoring a backup or reinstalling. Backups are scheduled independently; they are not proof that you woke up. A wake-up check is scheduled only after in-app completion.")
                Text("Keep a separate trusted alarm until you have tested WakeForce on your device, including a locked screen, Focus, silent mode, Bluetooth and a restart.")
            }
        }.navigationTitle("Limits & safety")
    }
}

struct OnboardingView: View {
    @EnvironmentObject var store: AppStore
    @AppStorage("onboarded") private var onboarded = false
    @State private var page = 0
    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                Spacer()
                Image(systemName: page == 0 ? "sunrise.fill" : (page == 1 ? "brain.head.profile" : "checkmark.shield.fill")).font(.system(size: 80)).foregroundStyle(.orange).accessibilityHidden(true)
                Text(LocalizedStringKey(page == 0 ? "Meet your morning force." : (page == 1 ? "Wake your mind." : "Know your safety net."))).font(.system(.largeTitle, design: .rounded, weight: .bold)).multilineTextAlignment(.center)
                Text(LocalizedStringKey(page == 0 ? "Original sounds. Purposeful challenges. A calmer start, earned." : (page == 1 ? "Choose math, gentle motion, memory or a QR code. Strict mode disables in-app snooze. Emergency dismissal remains available." : "Allow alarms, review the system limits, and test a real alarm on your device. iOS always retains its system stop controls."))).multilineTextAlignment(.center).foregroundStyle(.secondary)
                if page == 2 { NavigationLink("Read limits & hearing safety") { SafetyView() }; Button("Allow alarms") { Task { await store.authorize() } }.buttonStyle(.bordered) }
                Spacer()
                HStack { ForEach(0..<3) { index in Circle().fill(index == page ? Color.orange : Color.secondary.opacity(0.3)).frame(width: 8, height: 8) } }.accessibilityLabel(Text("Page \(page + 1) of 3"))
                Button(LocalizedStringKey(page == 2 ? "Begin" : "Continue")) { if page == 2 { onboarded = true } else { page += 1 } }.buttonStyle(ForceButtonStyle())
            }.padding(28)
        }
    }
}
