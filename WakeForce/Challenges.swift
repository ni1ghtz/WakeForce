import SwiftUI
import CoreMotion
import AVFoundation

struct RingingView: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let alarm: WakeAlarm
    @State private var challengeStarted = false
    @State private var emergency = false
    @State private var emergencyText = ""
    var body: some View {
        ScrollView {
            VStack(spacing: 28) {
                ErrorNotice()
                Image(systemName: "sunrise.fill").font(.system(size: 60)).foregroundStyle(.orange).accessibilityHidden(true)
                Text("Time to rise.").font(.system(.largeTitle, design: .rounded, weight: .bold))
                Text(alarm.label).font(.title2)
                Text(Date.now, style: .time).font(.system(.largeTitle, design: .rounded)).monospacedDigit()
                if challengeStarted {
                    ChallengeView(alarm: alarm) { Task { await store.complete() } }
                } else {
                    Button("Start wake challenge") { withAnimation(reduceMotion ? nil : .easeInOut) { challengeStarted = true } }.buttonStyle(ForceButtonStyle()).accessibilityIdentifier("startChallenge")
                }
                if !alarm.strict { Button("Snooze") { Task { await store.snooze() } }.buttonStyle(.bordered).controlSize(.large).disabled(store.busy) }
                Button("Emergency dismissal", role: .destructive) { emergency = true }.frame(minHeight: 44)
                Text("Challenges protect dismissal inside WakeForce. iOS always allows you to stop its system alarm.").font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
            }.padding(28).frame(maxWidth: 600)
        }.background(Color(uiColor: .systemBackground))
            .sheet(isPresented: $emergency) {
                NavigationStack {
                    Form {
                        Text("Use this if you feel unwell, cannot safely complete a challenge, or need to stop immediately. This is recorded as an emergency dismissal.")
                        Text("Type STOP to confirm.")
                        TextField("STOP", text: $emergencyText).textInputAutocapitalization(.characters).autocorrectionDisabled().accessibilityIdentifier("emergencyText")
                        Button("Stop alarm", role: .destructive) { Task { await store.complete(emergency: true); if store.ringing == nil { emergency = false } } }.disabled(emergencyText.uppercased().trimmingCharacters(in: .whitespaces) != "STOP" || store.busy)
                    }.navigationTitle("Emergency dismissal").toolbar { Button("Cancel") { emergency = false } }
                }.interactiveDismissDisabled(store.busy)
            }
    }
}

struct ChallengeView: View {
    let alarm: WakeAlarm
    let completion: () -> Void
    @State private var equation = Equation.random(.easy)
    @State private var answer = ""
    @State private var completed = 0
    @State private var incorrect = false
    @State private var scanner = false
    @State private var sequence: [Int] = []
    @State private var entered: [Int] = []
    @State private var revealing = true
    @State private var memoryRound = 0
    @State private var solved = false
    @StateObject private var motion = ShakeMonitor()
    private func finish() { guard !solved else { return }; solved = true; motion.stop(); completion() }
    var body: some View {
        VStack(spacing: 20) {
            switch alarm.challenge {
            case .math:
                Text("Question \(min(completed + 1, alarm.questions)) of \(alarm.questions)").font(.headline)
                Text(equation.text).font(.system(.largeTitle, design: .rounded, weight: .bold)).minimumScaleFactor(0.5)
                TextField("Answer", text: $answer).keyboardType(.numberPad).textFieldStyle(.roundedBorder).font(.title).accessibilityIdentifier("mathAnswer")
                Button("Check answer") {
                    let digits = answer.trimmingCharacters(in: .whitespacesAndNewlines)
                    let normalized = digits.compactMap { $0.wholeNumberValue }.map(String.init).joined()
                    if normalized.count == digits.count, Int(normalized) == equation.answer {
                        completed += 1; incorrect = false; answer = ""
                        if completed >= alarm.questions { finish() } else { equation = .random(alarm.difficulty) }
                    } else { incorrect = true; answer = "" }
                }.buttonStyle(ForceButtonStyle()).disabled(solved)
            case .shake:
                Text("Gently move your phone").font(.title2.bold())
                Text("Keep a secure grip. Do not shake forcefully. Stop if movement is uncomfortable; emergency dismissal is always available.").font(.footnote)
                ProgressView(value: Double(motion.count), total: 15).tint(.orange)
                Text("\(motion.count) / 15").font(.title.monospacedDigit())
                if !motion.available { Text("Motion is unavailable. Use emergency dismissal.").foregroundStyle(.red) }
            case .memory:
                Text(LocalizedStringKey(revealing ? "Remember the numbered order" : "Tap the cells in order")).font(.headline)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 3), spacing: 12) {
                    ForEach(0..<9) { index in
                        Button {
                            guard !revealing, !solved else { return }
                            if sequence[entered.count] == index {
                                entered.append(index)
                                if entered.count == sequence.count { finish() }
                            } else { incorrect = true; prepareMemory() }
                        } label: {
                            ZStack {
                                RoundedRectangle(cornerRadius: 16).fill(entered.contains(index) ? Color.green.opacity(0.4) : Color.orange.opacity(0.16))
                                if revealing, let position = sequence.firstIndex(of: index) { Text("\(position + 1)").font(.title.bold()) }
                                else { Text("\(index + 1)").font(.caption).foregroundStyle(.secondary) }
                            }.frame(minHeight: 70)
                        }.accessibilityLabel(memoryLabel(index)).disabled(revealing || solved)
                    }
                }
                if revealing { Text("The pattern hides after 5 seconds.").font(.footnote) }
            case .qr:
                Image(systemName: "qrcode.viewfinder").font(.system(size: 80)).foregroundStyle(.orange)
                Text("Scan your saved QR code").font(.headline)
                Button("Open camera") { scanner = true }.buttonStyle(ForceButtonStyle()).disabled(solved)
            }
            if solved { Button("Finish wake-up") { completion() }.buttonStyle(ForceButtonStyle()) }
            if incorrect { Text("Try again").foregroundStyle(.red).accessibilityAddTraits(.updatesFrequently) }
        }
        .task { equation = .random(alarm.difficulty); if alarm.challenge == .memory { prepareMemory() }; if alarm.challenge == .shake { motion.start() } }
        .task(id: memoryRound) {
            guard alarm.challenge == .memory else { return }
            do { try await Task.sleep(for: .seconds(5)); revealing = false } catch { }
        }
        .onChange(of: motion.count) { _, value in if value >= 15 { finish() } }
        .onDisappear { motion.stop() }
        .sheet(isPresented: $scanner) { QRScanner { code in scanner = false; if code == alarm.qrValue { finish() } else { incorrect = true } } }
    }
    private func prepareMemory() {
        entered = []; sequence = Array((0..<9).shuffled().prefix(alarm.difficulty == .hard ? 6 : (alarm.difficulty == .medium ? 5 : 3)))
        revealing = true; memoryRound += 1
    }
    private func memoryLabel(_ index: Int) -> Text {
        if revealing, let position = sequence.firstIndex(of: index) { return Text("Cell \(index + 1), order \(position + 1)") }
        return Text("Cell \(index + 1)")
    }
}

@MainActor
final class ShakeMonitor: ObservableObject {
    @Published var count = 0
    @Published var available = true
    private let manager = CMMotionManager()
    private var last = Date.distantPast
    func start() {
        available = manager.isDeviceMotionAvailable
        guard available else { return }
        manager.deviceMotionUpdateInterval = 0.1
        manager.startDeviceMotionUpdates(to: .main) { [weak self] motion, error in
            guard let self, let a = motion?.userAcceleration, error == nil else { return }
            let magnitude = sqrt(a.x*a.x + a.y*a.y + a.z*a.z)
            if magnitude > 0.8, Date.now.timeIntervalSince(self.last) > 0.6 { self.count = min(15, self.count + 1); self.last = .now }
        }
    }
    func stop() { manager.stopDeviceMotionUpdates() }
}

struct QRScanner: View {
    @Environment(\.dismiss) private var dismiss
    let scanned: (String) -> Void
    @State private var allowed = false
    @State private var checked = false
    var body: some View {
        NavigationStack {
            Group {
                if allowed { CameraView(scanned: scanned).ignoresSafeArea(edges: .bottom).overlay(alignment: .bottom) { Text("Point the camera at a QR code").padding().background(.ultraThinMaterial, in: Capsule()).padding() } }
                else if checked {
                    ContentUnavailableView { Label("Camera access needed", systemImage: "camera") } description: { Text("Allow camera access in Settings to scan your QR code.") } actions: { Button("Open Settings") { if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) } } }
                } else { ProgressView() }
            }.navigationTitle("Scan QR code").toolbar { Button("Cancel") { dismiss() } }
                .task { allowed = await AVCaptureDevice.requestAccess(for: .video); checked = true }
        }
    }
}

struct CameraView: UIViewControllerRepresentable {
    let scanned: (String) -> Void
    func makeUIViewController(context: Context) -> CameraController { let controller = CameraController(); controller.scanned = scanned; return controller }
    func updateUIViewController(_ controller: CameraController, context: Context) { }
    static func dismantleUIViewController(_ controller: CameraController, coordinator: ()) { controller.stop() }
}
final class CameraController: UIViewController, AVCaptureMetadataOutputObjectsDelegate {
    let session = AVCaptureSession()
    private let queue = DispatchQueue(label: "WakeForce.camera")
    private var preview: AVCaptureVideoPreviewLayer?
    var scanned: ((String) -> Void)?
    private var delivered = false
    override func viewDidLoad() {
        super.viewDidLoad()
        guard let device = AVCaptureDevice.default(for: .video), let input = try? AVCaptureDeviceInput(device: device), session.canAddInput(input) else { showError(); return }
        session.addInput(input)
        let output = AVCaptureMetadataOutput()
        guard session.canAddOutput(output) else { showError(); return }
        session.addOutput(output)
        output.setMetadataObjectsDelegate(self, queue: .main); output.metadataObjectTypes = [.qr]
        let layer = AVCaptureVideoPreviewLayer(session: session); layer.videoGravity = .resizeAspectFill
        view.layer.addSublayer(layer); preview = layer
        queue.async { [session] in session.startRunning() }
    }
    override func viewDidLayoutSubviews() { super.viewDidLayoutSubviews(); preview?.frame = view.bounds }
    func stop() { queue.async { [session] in session.stopRunning() } }
    private func showError() {
        let label = UILabel(); label.text = WakeLocale.text("Camera unavailable. Use emergency dismissal if needed."); label.numberOfLines = 0; label.textAlignment = .center
        label.frame = view.bounds.insetBy(dx: 24, dy: 80); label.autoresizingMask = [.flexibleWidth, .flexibleHeight]; view.addSubview(label)
    }
    func metadataOutput(_ output: AVCaptureMetadataOutput, didOutput metadataObjects: [AVMetadataObject], from connection: AVCaptureConnection) {
        guard !delivered, let code = metadataObjects.compactMap({ ($0 as? AVMetadataMachineReadableCodeObject)?.stringValue }).first else { return }
        delivered = true; stop(); scanned?(code)
    }
}
