import AppKit
import Carbon
import SwiftUI

@MainActor
final class ClipboardSettings: ObservableObject {
    @Published private(set) var limit = 200
    @Published private(set) var shortcut = Shortcut.defaultValue
    @Published private(set) var isRecording = false
    @Published private(set) var isReady = false
    @Published private(set) var limitError: String?
    @Published private(set) var shortcutError: String?

    private static let shortcutKey = "pickerShortcut"
    private var defaults: UserDefaults?
    private var store: HistoryStore?
    private var registration: GlobalShortcutRegistration?
    private var recorderMonitor: Any?
    private weak var recordingWindow: NSWindow?

    func connect(store: HistoryStore, defaults: UserDefaults, openPicker: @escaping () -> Void) {
        self.store = store
        self.defaults = defaults
        limit = store.limit
        if let data = defaults.data(forKey: Self.shortcutKey),
           let saved = try? JSONDecoder().decode(Shortcut.self, from: data) {
            shortcut = saved
        }
        let registration = GlobalShortcutRegistration { [weak self] in
            guard let self else { return }
            if self.isRecording, self.recordingWindow === NSApp.keyWindow {
                self.stopRecording()
                self.shortcutError = nil
            } else {
                openPicker()
            }
        }
        self.registration = registration
        if !registration.replace(with: shortcut) {
            shortcutError = "The saved shortcut is unavailable. Record another shortcut."
        }
        isReady = true
    }

    func updateLimit(_ limit: Int) {
        guard let store, limit != self.limit else { return }
        do {
            try store.setLimit(limit)
            self.limit = store.limit
            limitError = nil
        } catch {
            limitError = "Couldn’t change the history limit. Try again."
        }
    }

    func toggleRecording() {
        if isRecording {
            stopRecording()
            return
        }
        guard let window = NSApp.keyWindow,
              let monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown, handler: { [weak self] event in
                  guard let self else { return event }
                  return self.record(event)
              }) else { return }
        recorderMonitor = monitor
        recordingWindow = window
        shortcutError = nil
        isRecording = true
    }

    func windowResignedKey(_ window: NSWindow?) {
        if isRecording, window === recordingWindow {
            stopRecording()
        }
    }

    func stopRecording() {
        if let recorderMonitor { NSEvent.removeMonitor(recorderMonitor) }
        recorderMonitor = nil
        recordingWindow = nil
        isRecording = false
    }

    func invalidate() {
        stopRecording()
        registration?.invalidate()
    }

    private func record(_ event: NSEvent) -> NSEvent? {
        guard let window = recordingWindow, (event.window ?? NSApp.keyWindow) === window else { return event }
        guard !event.isARepeat else { return nil }
        if Int(event.keyCode) == kVK_Escape {
            stopRecording()
        } else if let candidate = Shortcut(event: event), let data = try? JSONEncoder().encode(candidate) {
            if registration?.replace(with: candidate) == true {
                defaults?.set(data, forKey: Self.shortcutKey)
                shortcut = candidate
                shortcutError = nil
                stopRecording()
            } else {
                shortcutError = "That shortcut is unavailable. Try another."
            }
        } else {
            shortcutError = "Use Command, Control, or Option with another key."
        }
        return nil
    }
}

struct ClipboardSettingsView: View {
    @ObservedObject var settings: ClipboardSettings

    var body: some View {
        Form {
            LabeledContent("Open picker shortcut") {
                Button(settings.isRecording ? "Press shortcut…" : settings.shortcut.label) {
                    settings.toggleRecording()
                }
                .accessibilityHint(settings.isRecording ? "Press Escape to cancel" : "Record a new shortcut")
            }
            if let error = settings.shortcutError {
                Text(error).foregroundStyle(.red)
            }

            Picker("History limit", selection: Binding(
                get: { settings.limit }, set: { settings.updateLimit($0) }
            )) {
                ForEach(HistoryStore.supportedLimits, id: \.self) { limit in
                    Text("\(limit) items").tag(limit)
                }
            }
            .pickerStyle(.radioGroup)
            if let error = settings.limitError {
                Text(error).foregroundStyle(.red)
            }
        }
        .formStyle(.grouped)
        .disabled(!settings.isReady)
        .frame(width: 420)
        .fixedSize(horizontal: false, vertical: true)
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didResignKeyNotification)) { notification in
            settings.windowResignedKey(notification.object as? NSWindow)
        }
        .onDisappear { settings.stopRecording() }
    }
}
