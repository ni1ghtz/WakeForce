import SwiftUI
import UserNotifications

@main
struct WakeForceApp: App {
    @StateObject private var store = AppStore()
    @AppStorage("language") private var language = "system"
    @AppStorage("appearance") private var appearance = "dark"
    private let bridge = NotificationBridge()
    var body: some Scene {
        WindowGroup {
            RootView().environmentObject(store)
                .environment(\.locale, language == "system" ? .current : Locale(identifier: language))
                .environment(\.layoutDirection, (language == "ar" || (language == "system" && Locale.current.language.languageCode?.identifier == "ar")) ? .rightToLeft : .leftToRight)
                .preferredColorScheme(appearance == "system" ? nil : (appearance == "dark" ? .dark : .light))
                .tint(.orange)
                .task {
                    bridge.onAlarm = { id in store.ring(id: id) }
                    UNUserNotificationCenter.current().delegate = bridge
                    await store.refreshPermission()
                    store.openPendingAlarm()
                    await store.scheduler.observe { id in store.ring(id: id) }
                }
        }
    }
}

struct RootView: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.scenePhase) private var phase
    @AppStorage("onboarded") private var onboarded = false
    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()
    var body: some View {
        TabView {
            Dashboard().tabItem { Label("Alarms", systemImage: "alarm.fill") }
            StatisticsView().tabItem { Label("Insights", systemImage: "chart.bar.fill") }
            SettingsView().tabItem { Label("Settings", systemImage: "gearshape.fill") }
        }
        .sheet(isPresented: Binding(get: { !onboarded }, set: { onboarded = !$0 })) { OnboardingView().interactiveDismissDisabled() }
        .fullScreenCover(item: $store.ringing) { alarm in RingingView(alarm: alarm).interactiveDismissDisabled() }
        .safeAreaInset(edge: .top) { ErrorNotice() }
        .onReceive(timer) { _ in if phase == .active { store.tick() } }
        .onReceive(NotificationCenter.default.publisher(for: .init("WakeForce.openAlarm"))) { _ in store.openPendingAlarm() }
        .onChange(of: phase) { _, value in if value == .active { store.openPendingAlarm(); Task { await store.refreshPermission() } } }
    }
}

struct Dashboard: View {
    @EnvironmentObject var store: AppStore
    @State private var editing: WakeAlarm?
    @State private var deleting: WakeAlarm?
    var next: Date? { store.data.alarms.filter(\.enabled).compactMap { $0.nextDate() }.min() }
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    VStack(alignment: .leading, spacing: 12) {
                        Label("RISE WITH INTENTION", systemImage: "sunrise.fill").font(.caption.weight(.bold)).tracking(WakeLocale.current.language.languageCode?.identifier == "ar" ? 0 : 2).foregroundStyle(.orange)
                        Text("Own your morning.").font(.system(.largeTitle, design: .rounded, weight: .bold))
                        if let next { Text(next, style: .relative).font(.title2.monospacedDigit()); Text("Until your next alarm").foregroundStyle(.secondary) }
                        else { Text("Your next chapter starts here.").foregroundStyle(.secondary) }
                    }.frame(maxWidth: .infinity, alignment: .leading).padding(24).background(.orange.opacity(0.1), in: RoundedRectangle(cornerRadius: 28))
                    if store.data.pendingConfirmation != nil {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Wake-up check scheduled").font(.headline)
                            if let date = store.data.confirmationDate { Text(date, style: .time) }
                            Button("I am awake") { Task { await store.confirmAwake() } }.buttonStyle(ForceButtonStyle())
                        }.padding().background(.secondary.opacity(0.12), in: RoundedRectangle(cornerRadius: 20))
                    }
                    if store.data.alarms.isEmpty {
                        ContentUnavailableView("Make room for a better morning", systemImage: "alarm", description: Text("Tap + to create your first alarm."))
                    }
                    ForEach(store.data.alarms.sorted { ($0.hour, $0.minute) < ($1.hour, $1.minute) }) { alarm in
                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                Button { editing = alarm } label: {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(alarm.timeText).font(.system(.largeTitle, design: .rounded, weight: .semibold)).monospacedDigit()
                                        Text(alarm.label).font(.headline)
                                    }.foregroundStyle(.primary)
                                }.accessibilityLabel(Text("Edit alarm") + Text(" ") + Text(alarm.timeText)).accessibilityIdentifier("editAlarm")
                                Spacer()
                                Toggle("Enabled", isOn: Binding(get: { alarm.enabled }, set: { enabled in var updated = alarm; updated.enabled = enabled; Task { _ = await store.save(updated) } })).labelsHidden().disabled(store.busy).accessibilityLabel(Text("Enabled") + Text(" ") + Text(alarm.label))
                            }
                            HStack {
                                Label(LocalizedStringKey(alarm.challenge.rawValue), systemImage: alarm.challenge.symbol)
                                Spacer()
                                Text(alarm.weekdays.isEmpty ? WakeLocale.text("Once") : alarm.weekdays.sorted().map { WakeLocale.calendar.shortWeekdaySymbols[$0 - 1] }.joined(separator: " "))
                                Button(role: .destructive) { deleting = alarm } label: { Image(systemName: "trash").frame(width: 44, height: 44) }.accessibilityLabel("Delete alarm")
                            }.font(.caption).foregroundStyle(.secondary)
                        }.padding(20).background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 24))
                    }
                    Button { store.setBedtime() } label: { Label(LocalizedStringKey(store.data.bedtime == nil ? "Start sleep log" : "Cancel sleep log"), systemImage: "moon.zzz.fill").frame(maxWidth: .infinity) }.buttonStyle(.bordered).controlSize(.large)
                    Text("Sleep duration is measured from your manual sleep log to challenge completion. It is not medical sleep tracking.").font(.footnote).foregroundStyle(.secondary)
                }.padding(20)
            }.background(Color(uiColor: .systemGroupedBackground))
                .navigationTitle("WakeForce")
                .toolbar { ToolbarItem(placement: .primaryAction) { Button { editing = WakeAlarm() } label: { Image(systemName: "plus.circle.fill").font(.title2) }.accessibilityLabel("Add alarm").accessibilityIdentifier("addAlarm") } }
                .sheet(item: $editing) { AlarmEditor(alarm: $0) }
                .confirmationDialog("Delete this alarm?", isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }), titleVisibility: .visible) { Button("Delete", role: .destructive) { if let alarm = deleting { Task { await store.delete(alarm) } }; deleting = nil } }
        }
    }
}

struct ForceButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.headline).frame(maxWidth: .infinity, minHeight: 52).foregroundStyle(.white)
            .background(LinearGradient(colors: [.orange, .red], startPoint: .leading, endPoint: .trailing), in: RoundedRectangle(cornerRadius: 18))
            .opacity(configuration.isPressed ? 0.75 : 1)
    }
}

struct ErrorNotice: View {
    @EnvironmentObject var store: AppStore
    var body: some View {
        if let message = store.error {
            VStack(alignment: .leading, spacing: 8) {
                Label("Action needed", systemImage: "exclamationmark.triangle.fill").font(.headline)
                Text(message).font(.footnote)
                Button("Dismiss message") { store.error = nil }.frame(minHeight: 44)
            }.padding().frame(maxWidth: .infinity, alignment: .leading).background(.orange.opacity(0.18)).accessibilityElement(children: .contain)
        }
    }
}

struct AlarmEditor: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @State var alarm: WakeAlarm
    @State private var scanner = false
    @State private var previewWarning = false
    @State private var saving = false
    private var time: Binding<Date> { Binding(get: { Calendar.current.date(from: DateComponents(hour: alarm.hour, minute: alarm.minute)) ?? .now }, set: { alarm.hour = Calendar.current.component(.hour, from: $0); alarm.minute = Calendar.current.component(.minute, from: $0) }) }
    var body: some View {
        NavigationStack {
            Form {
                if store.error != nil { Section { ErrorNotice() } }
                Section {
                    DatePicker("Time", selection: time, displayedComponents: .hourAndMinute).datePickerStyle(.wheel).labelsHidden().frame(maxWidth: .infinity)
                    TextField("Label", text: $alarm.label).accessibilityIdentifier("alarmLabel")
                    Toggle("Enabled", isOn: $alarm.enabled)
                }
                Section("Repeat") {
                    ForEach(1...7, id: \.self) { day in
                        Toggle(WakeLocale.calendar.weekdaySymbols[day - 1], isOn: Binding(get: { alarm.weekdays.contains(day) }, set: { if $0 { alarm.weekdays.insert(day) } else { alarm.weekdays.remove(day) } }))
                    }
                }
                Section("Wake challenge") {
                    Picker("Challenge", selection: $alarm.challenge) { ForEach(ChallengeKind.allCases) { Text(LocalizedStringKey($0.rawValue)).tag($0) } }
                    if alarm.challenge == .math {
                        Picker("Difficulty", selection: $alarm.difficulty) { ForEach(Difficulty.allCases, id: \.self) { Text(LocalizedStringKey($0.rawValue)).tag($0) } }
                        Stepper("Questions: \(alarm.questions)", value: $alarm.questions, in: 1...20)
                    }
                    if alarm.challenge == .qr {
                        TextField("Exact QR content", text: $alarm.qrValue).textInputAutocapitalization(.never).autocorrectionDisabled()
                        Button("Scan target QR code") { scanner = true }
                        Text("Keep the printed QR code somewhere you must get out of bed to reach. Content stays on this device.").font(.footnote)
                    }
                    Toggle("Strict mode", isOn: $alarm.strict)
                    Text("Strict mode removes in-app snooze. iOS stop controls and emergency dismissal remain available.").font(.footnote).foregroundStyle(.secondary)
                }
                Section("Safety net") {
                    Stepper("Snooze minutes: \(alarm.snoozeMinutes)", value: $alarm.snoozeMinutes, in: 1...30).disabled(alarm.strict)
                    Stepper("Wake-up check minutes: \(alarm.confirmationMinutes)", value: $alarm.confirmationMinutes, in: 0...30)
                    Stepper("Backup minutes: \(alarm.backupMinutes)", value: $alarm.backupMinutes, in: 0...30)
                    Text("Zero disables the check or backup. A backup is scheduled in advance. A wake-up check is scheduled after challenge completion; confirm from the dashboard to cancel it.").font(.footnote).foregroundStyle(.secondary)
                }
                Section("Sound & haptics") {
                    NavigationLink { SoundPickerView(selection: $alarm.sound) } label: { LabeledContent("Sound", value: SoundLibrary.shared.name(for: alarm.sound)) }.accessibilityIdentifier("chooseAlarmSound")
                    Button("Preview sound") { previewWarning = true }
                    Toggle("Escalate foreground sound", isOn: $alarm.escalating)
                    Toggle("Foreground vibration", isOn: $alarm.vibration)
                    Text("Escalation and vibration apply while WakeForce is active. System alarm volume and haptics are controlled by iOS.").font(.footnote).foregroundStyle(.secondary)
                }
            }.navigationTitle("Edit alarm").navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                    ToolbarItem(placement: .confirmationAction) { Button("Save") { saving = true; Task { if await store.save(alarm) { dismiss() }; saving = false } }.disabled(!alarm.valid || saving || store.busy).accessibilityIdentifier("saveAlarm") }
                }
                .sheet(isPresented: $scanner) { QRScanner { alarm.qrValue = $0; scanner = false } }
                .alert("Hearing safety", isPresented: $previewWarning) { Button("Play 4-second preview") { if let message = store.audio.start(alarm, preview: true) { store.error = message } }; Button("Cancel", role: .cancel) {} } message: { Text("Remove headphones and keep the phone away from your ears. Preview gain is reduced, but device volume still matters.") }
                .onDisappear { if store.ringing == nil { store.audio.stop() } }
        }
    }
}
