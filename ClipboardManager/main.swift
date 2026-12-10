import AppKit
import OSLog
import SwiftUI

struct ClipboardManagerApp: App {
    @NSApplicationDelegateAdaptor(ClipboardManagerDelegate.self) private var delegate

    var body: some Scene {
        Settings {
            ClipboardSettingsView(settings: delegate.settings)
        }
    }
}

final class ClipboardManagerDelegate: NSObject, NSApplicationDelegate {
    @MainActor let settings = ClipboardSettings()
    private let logger = Logger(subsystem: "local.clipboardmanager.app", category: "History")
    private var pickerController: PickerController?
    private var clipboardMonitor: ClipboardMonitor?
    private var pollTimer: Timer?

    func applicationDidFinishLaunching(_ notification: Notification) {
        do {
            let support = try FileManager.default.url(
                for: .applicationSupportDirectory,
                in: .userDomainMask,
                appropriateFor: nil,
                create: true
            )
            let suite = ProcessInfo.processInfo.environment["CLIPBOARD_MANAGER_PREFERENCES_SUITE"]
            let defaults = suite.flatMap(UserDefaults.init(suiteName:)) ?? .standard
            let store = try HistoryStore(directory: support.appendingPathComponent("ClipboardManager"), defaults: defaults)
            startClipboardFlow(store: store, defaults: defaults)
        } catch {
            logger.error("Could not open clipboard history.")
        }
    }

    @MainActor
    private func startClipboardFlow(store: HistoryStore, defaults: UserDefaults) {
        let source = GeneralClipboardSource()
        let monitor = ClipboardMonitor(source: source, onSnapshot: { [logger] snapshot in
            MainActor.assumeIsolated {
                do {
                    try store.capture(snapshot)
                } catch {
                    logger.error("Could not save clipboard history.")
                }
            }
        })
        clipboardMonitor = monitor
        let picker = PickerController(store: store, monitor: monitor, writeSnapshot: source.write)
        pickerController = picker
        settings.connect(store: store, defaults: defaults) { [weak picker] in
            picker?.openPicker()
        }
        let timer = Timer(timeInterval: 0.5, target: self, selector: #selector(pollClipboard),
                          userInfo: nil, repeats: true)
        pollTimer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    @objc private func pollClipboard(_ timer: Timer) {
        clipboardMonitor?.tick()
    }

    func applicationWillTerminate(_ notification: Notification) {
        pollTimer?.invalidate()
        settings.invalidate()
    }
}

ClipboardManagerApp.main()
