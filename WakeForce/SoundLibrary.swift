import Foundation
import AVFoundation
import SwiftUI
import UniformTypeIdentifiers

struct ImportedSound: Codable, Identifiable, Equatable {
    let id: String
    let name: String
    let duration: Double
}

enum SoundFiles {
    static let builtins = ["Siren", "Reveille", "Ignition", "Pulse", "Daybreak"]
    static var directory: URL {
        FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask)[0].appendingPathComponent("Sounds", isDirectory: true)
    }
    static func isImportedID(_ id: String) -> Bool {
        id.hasPrefix("wf_") && UUID(uuidString: String(id.dropFirst(3))) != nil
    }
    static func url(for id: String) -> URL? {
        if builtins.contains(id) { return Bundle.main.url(forResource: id, withExtension: "wav") }
        guard isImportedID(id) else { return nil }
        let url = directory.appendingPathComponent(id + ".wav")
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }
}

enum SoundImportError: LocalizedError {
    case unsupported, invalidStart, empty, missing, limit
    var errorDescription: String? {
        switch self {
        case .unsupported: WakeLocale.text("This audio cannot be decoded. Choose an unprotected audio file from Files.")
        case .invalidStart: WakeLocale.text("Choose a start time inside the audio file.")
        case .empty: WakeLocale.text("The selected audio is empty or too short.")
        case .missing: WakeLocale.text("This sound is missing. Import it again or choose a built-in sound.")
        case .limit: WakeLocale.text("Your library holds up to 20 imported sounds. Delete an unused sound first.")
        }
    }
}

/// Decodes only the requested segment, off the main actor. No DRM removal or downloads.
enum SoundConverter {
    static let maximumSeconds = 29.0
    static func duration(of url: URL) throws -> Double {
        let file = try AVAudioFile(forReading: url)
        let rate = file.processingFormat.sampleRate
        guard rate.isFinite, (8000...192000).contains(rate), (1...8).contains(Int(file.processingFormat.channelCount)) else { throw SoundImportError.unsupported }
        let duration = Double(file.length) / rate
        guard duration.isFinite, duration >= 0.25 else { throw SoundImportError.empty }
        return duration
    }
    static func convert(source url: URL, start: Double, destination: URL) throws -> Double {
        guard start.isFinite, start >= 0 else { throw SoundImportError.invalidStart }
        var written: AVAudioFramePosition = 0
        do {
            try autoreleasepool {
                let duration = try duration(of: url)
                guard start < duration - 0.1 else { throw SoundImportError.invalidStart }
                let source = try AVAudioFile(forReading: url)
                let sourceFormat = source.processingFormat
                source.framePosition = AVAudioFramePosition(start * sourceFormat.sampleRate)
                var remaining = min(source.length - source.framePosition, AVAudioFramePosition(maximumSeconds * sourceFormat.sampleRate))
                guard let target = AVAudioFormat(commonFormat: .pcmFormatInt16, sampleRate: 22050, channels: 1, interleaved: true),
                      let converter = AVAudioConverter(from: sourceFormat, to: target),
                      let buffer = AVAudioPCMBuffer(pcmFormat: target, frameCapacity: 4096) else { throw SoundImportError.unsupported }
                let output = try AVAudioFile(forWriting: destination, settings: target.settings, commonFormat: .pcmFormatInt16, interleaved: true)
                let maximumFrames = AVAudioFramePosition(maximumSeconds * target.sampleRate)
                var readError: Error?
                while written < maximumFrames {
                    var conversionError: NSError?
                    let status = converter.convert(to: buffer, error: &conversionError) { requested, state in
                        guard remaining > 0 else { state.pointee = .endOfStream; return nil }
                        let count = AVAudioFrameCount(min(remaining, AVAudioFramePosition(min(requested, 4096))))
                        guard let input = AVAudioPCMBuffer(pcmFormat: sourceFormat, frameCapacity: count) else {
                            readError = SoundImportError.unsupported; state.pointee = .endOfStream; return nil
                        }
                        do {
                            try source.read(into: input, frameCount: count)
                            remaining -= AVAudioFramePosition(input.frameLength)
                            if input.frameLength == 0 { remaining = 0; state.pointee = .endOfStream; return nil }
                            state.pointee = .haveData; return input
                        } catch { readError = error; state.pointee = .endOfStream; return nil }
                    }
                    if let readError { throw readError }
                    if let conversionError { throw conversionError }
                    buffer.frameLength = min(buffer.frameLength, AVAudioFrameCount(maximumFrames - written))
                    if buffer.frameLength > 0 { try output.write(from: buffer); written += AVAudioFramePosition(buffer.frameLength) }
                    if status == .endOfStream { break }
                    if status == .error || buffer.frameLength == 0 { throw SoundImportError.unsupported }
                }
                guard written >= 22050 / 4 else { throw SoundImportError.empty }
            }
            try FileManager.default.setAttributes([.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication], ofItemAtPath: destination.path)
            return Double(written) / 22050
        } catch { try? FileManager.default.removeItem(at: destination); throw error }
    }
}

@MainActor
final class SoundLibrary: ObservableObject {
    static let shared = SoundLibrary()
    @Published private(set) var sounds: [ImportedSound] = []
    @Published private(set) var loadError: String?
    private let manifest: URL
    init(directory: URL = SoundFiles.directory) {
        manifest = directory.appendingPathComponent("library.json")
        do {
            if FileManager.default.fileExists(atPath: manifest.path) {
                let saved = try JSONDecoder().decode([ImportedSound].self, from: Data(contentsOf: manifest))
                guard saved.count <= 20, saved.allSatisfy({ SoundFiles.isImportedID($0.id) && $0.duration.isFinite && $0.duration > 0 && $0.duration <= 29.01 }), Set(saved.map(\.id)).count == saved.count else { throw CocoaError(.fileReadCorruptFile) }
                sounds = saved
            }
        } catch { loadError = error.localizedDescription }
    }
    func name(for id: String) -> String { sounds.first { $0.id == id }?.name ?? WakeLocale.text(id) }
    func add(source: URL, start: Double, name: String) async throws -> String {
        guard loadError == nil else { throw CocoaError(.fileReadCorruptFile) }
        guard sounds.count < 20 else { throw SoundImportError.limit }
        let directory = manifest.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let id = "wf_" + UUID().uuidString
        let output = directory.appendingPathComponent(id + ".wav")
        let duration = try await Task.detached(priority: .userInitiated) { try SoundConverter.convert(source: source, start: start, destination: output) }.value
        let cleanName = String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(100))
        let item = ImportedSound(id: id, name: cleanName.isEmpty ? WakeLocale.text("Imported audio") : cleanName, duration: duration)
        do { let next = sounds + [item]; try write(next); sounds = next }
        catch { try? FileManager.default.removeItem(at: output); throw error }
        return id
    }
    func remove(_ sound: ImportedSound) throws {
        guard loadError == nil else { throw CocoaError(.fileReadCorruptFile) }
        let next = sounds.filter { $0.id != sound.id }
        try write(next); sounds = next
        // A leftover file after a filesystem failure is safer than a dangling OS sound reference.
        let file = manifest.deletingLastPathComponent().appendingPathComponent(sound.id + ".wav")
        if FileManager.default.fileExists(atPath: file.path) { try FileManager.default.removeItem(at: file) }
    }
    private func write(_ value: [ImportedSound]) throws {
        try JSONEncoder().encode(value).write(to: manifest, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }
}

private struct AudioImportRequest: Identifiable {
    let id = UUID()
    let url: URL
    let scoped: Bool
}

struct SoundPickerView: View {
    @EnvironmentObject var store: AppStore
    @ObservedObject private var library = SoundLibrary.shared
    @Binding var selection: String
    @State private var choosingFile = false
    @State private var request: AudioImportRequest?
    @State private var removing: ImportedSound?
    var body: some View {
        List {
            if let error = library.loadError { Section { Text(error).foregroundStyle(.red) } }
            Section("Built-in sounds") {
                ForEach(SoundFiles.builtins, id: \.self) { id in
                    Button { selection = id } label: { HStack { Text(LocalizedStringKey(id)); Spacer(); if selection == id { Image(systemName: "checkmark.circle.fill").foregroundStyle(.orange) } } }.foregroundStyle(.primary).accessibilityIdentifier("sound-" + id)
                }
            }
            Section("My audio") {
                Button { choosingFile = true } label: { Label("Import audio from Files", systemImage: "square.and.arrow.down") }.disabled(library.sounds.count >= 20 || library.loadError != nil).accessibilityIdentifier("importAudio")
                Text("Choose an unprotected MP3, M4A, WAV or another supported audio file. Pick the start of a clip up to 29 seconds long. The clip is copied to your iPhone and works offline.").font(.footnote).foregroundStyle(.secondary)
                ForEach(library.sounds) { sound in
                    HStack {
                        Button { selection = sound.id } label: {
                            HStack { VStack(alignment: .leading) { Text(sound.name); Text(Duration.seconds(sound.duration), format: .time(pattern: .minuteSecond)).font(.caption).foregroundStyle(.secondary) }; Spacer(); if selection == sound.id { Image(systemName: "checkmark.circle.fill").foregroundStyle(.orange) } }
                        }.foregroundStyle(.primary)
                        Button(role: .destructive) { removing = sound } label: { Image(systemName: "trash").frame(width: 44, height: 44) }.disabled(inUse(sound.id)).accessibilityLabel("Delete sound")
                    }
                    if inUse(sound.id) { Text("Selected or used by an alarm. Choose another sound before deleting.").font(.caption).foregroundStyle(.secondary) }
                }
            }
            Section { Text("Siren and Reveille are more insistent alarm patterns. Loudness still depends on iPhone volume. Remove headphones before testing; never hold the speaker near your ears.").font(.footnote) }
            ErrorNotice()
        }.navigationTitle("Alarm sounds")
            .fileImporter(isPresented: $choosingFile, allowedContentTypes: [.audio], allowsMultipleSelection: false) { result in
                do { if let url = try result.get().first { request = AudioImportRequest(url: url, scoped: url.startAccessingSecurityScopedResource()) } }
                catch { store.error = error.localizedDescription }
            }
            .sheet(item: $request) { item in
                AudioImportView(url: item.url) { selection = $0; request = nil }
                    .onDisappear { if item.scoped { item.url.stopAccessingSecurityScopedResource() } }
            }
            .confirmationDialog("Delete this sound?", isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } }), titleVisibility: .visible) {
                Button("Delete", role: .destructive) { if let sound = removing, !inUse(sound.id) { store.report { try library.remove(sound) } }; removing = nil }
            }
    }
    private func inUse(_ id: String) -> Bool { selection == id || store.data.alarms.contains { $0.sound == id } }
}

private struct AudioImportView: View {
    @Environment(\.dismiss) private var dismiss
    let url: URL
    let imported: (String) -> Void
    @State private var name = ""
    @State private var duration: Double?
    @State private var start = 0.0
    @State private var busy = false
    @State private var error: String?
    var body: some View {
        NavigationStack {
            Form {
                TextField("Sound name", text: $name)
                if let duration {
                    LabeledContent("Original duration", value: Duration.seconds(duration).formatted(.time(pattern: .minuteSecond)))
                    LabeledContent("Clip starts at", value: Duration.seconds(start).formatted(.time(pattern: .minuteSecond)))
                    Slider(value: $start, in: 0...max(0.01, duration - 0.25), step: 0.1).accessibilityLabel("Clip starts at")
                    LabeledContent("Clip duration", value: Duration.seconds(min(29, duration - start)).formatted(.time(pattern: .minuteSecond)))
                    Text("Only this clip is saved. Apple Music subscription tracks and DRM-protected files cannot be imported. You must have the audio file in Files.").font(.footnote).foregroundStyle(.secondary)
                    Button("Import and select") {
                        busy = true
                        Task {
                            do { let id = try await SoundLibrary.shared.add(source: url, start: start, name: name); imported(id) }
                            catch { self.error = error.localizedDescription }
                            busy = false
                        }
                    }.disabled(busy).accessibilityIdentifier("confirmImportAudio")
                } else if error == nil { ProgressView() }
                if busy { ProgressView("Preparing audio…") }
                if let error { Text(error).foregroundStyle(.red) }
            }.navigationTitle("Import audio")
                .disabled(busy)
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.disabled(busy) } }
                .interactiveDismissDisabled(busy)
                .task {
                    name = url.deletingPathExtension().lastPathComponent
                    do { duration = try await Task.detached { try SoundConverter.duration(of: url) }.value }
                    catch { self.error = WakeLocale.text("This audio cannot be decoded. Choose an unprotected audio file from Files.") }
                }
        }
    }
}
