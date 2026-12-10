import AppKit
import ImageIO
import SwiftUI

@MainActor
final class PickerController: NSObject, NSPopoverDelegate {
    let popover = NSPopover()
    var restoreError: String? { state.restoreError }

    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let store: HistoryStore
    private let monitor: ClipboardMonitor
    private let writeSnapshot: (ClipboardSnapshot) -> Int?
    private let state = PickerState()
    private let traceEnabled = ProcessInfo.processInfo.environment["CLIPBOARD_MANAGER_PICKER_TRACE"] == "1"
    private var eventMonitors: [Any] = []
    private var openPending = false
    private var hasActivated = false
    private var lastExternalApp: NSRunningApplication?
    private var returnApp: NSRunningApplication?

    convenience init(store: HistoryStore, monitor: ClipboardMonitor, write: @escaping (String) -> Int?) {
        self.init(store: store, monitor: monitor, writeSnapshot: { snapshot in
            snapshot.plainText.flatMap(write)
        })
    }

    // An unlabeled trailing closure remains the original text writer.
    @_disfavoredOverload
    init(store: HistoryStore, monitor: ClipboardMonitor, writeSnapshot: @escaping (ClipboardSnapshot) -> Int?) {
        self.store = store
        self.monitor = monitor
        self.writeSnapshot = writeSnapshot
        super.init()

        let icon = NSImage(systemSymbolName: "clipboard", accessibilityDescription: "Clipback")
        icon?.isTemplate = true
        if let button = statusItem.button {
            button.image = icon
            button.toolTip = "Clipback"
            button.setAccessibilityLabel("Clipback")
            button.target = self
            button.action = #selector(togglePicker)
            button.sendAction(on: .leftMouseDown)
        }

        // Dismiss explicitly so AppKit's status-item tracking cannot close a newly opened picker.
        popover.behavior = .applicationDefined
        popover.animates = false
        popover.delegate = self
        rememberExternalApp(NSWorkspace.shared.frontmostApplication)
        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(applicationActivated(_:)),
            name: NSWorkspace.didActivateApplicationNotification, object: nil
        )
        NotificationCenter.default.addObserver(
            self, selector: #selector(applicationBecameActive(_:)),
            name: NSApplication.didBecomeActiveNotification, object: NSApp
        )
        NotificationCenter.default.addObserver(
            self, selector: #selector(applicationResignedActive(_:)),
            name: NSApplication.didResignActiveNotification, object: NSApp
        )
        if traceEnabled {
            for name in [NSWindow.didBecomeKeyNotification, NSWindow.didResignKeyNotification] {
                NotificationCenter.default.addObserver(
                    self, selector: #selector(keyWindowChanged(_:)), name: name, object: nil
                )
            }
        }
        trace("status item configured")
    }

    @objc private func togglePicker() {
        let eventType = NSApp.currentEvent?.type
        trace("status action eventType=\(eventType?.rawValue.description ?? "none")")
        if popover.isShown {
            dismissAndReturnFocus(reason: "status toggle")
        } else if !openPending {
            requestOpen(waitForMouseRelease: eventType == .leftMouseDown)
        }
    }

    func openPicker() {
        requestOpen(waitForMouseRelease: false)
    }

    private func requestOpen(waitForMouseRelease: Bool) {
        guard !popover.isShown, !openPending else { return }
        rememberExternalApp(NSWorkspace.shared.frontmostApplication)
        returnApp = lastExternalApp
        openPending = true
        trace("open requested waitForMouseRelease=\(waitForMouseRelease)")
        DispatchQueue.main.async { [weak self] in
            self?.showAfterTracking(waitForMouseRelease: waitForMouseRelease)
        }
    }

    private func showAfterTracking(waitForMouseRelease: Bool) {
        // Mouse-down claims the native action even when another app owns the foreground.
        // Wait for release before asking AppKit to make the picker key.
        if waitForMouseRelease, NSEvent.pressedMouseButtons & 1 != 0 {
            DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(15)) { [weak self] in
                self?.showAfterTracking(waitForMouseRelease: true)
            }
        } else {
            showPicker()
        }
    }

    private func showPicker() {
        openPending = false
        guard let button = statusItem.button, button.window != nil else {
            trace("show skipped: anchor window unavailable")
            returnApp = nil
            return
        }
        state.reset(entries: (try? store.entries()) ?? [])
        popover.contentViewController = NSHostingController(rootView: PickerView(state: state, monitor: monitor) { [weak self] entry in
            self?.restore(entry)
        })
        trace("show requested")
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        trace("show returned")
        guard popover.isShown else {
            returnApp = nil
            return
        }
        installEventMonitors()
        if !NSApp.isActive || NSWorkspace.shared.frontmostApplication?.processIdentifier != ProcessInfo.processInfo.processIdentifier {
            trace("activation requested")
            NSApp.activate()
        }
        takeKeyboardFocus()
    }

    private func installEventMonitors() {
        let mouseDown: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        if let local = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, mouseDown], handler: { [weak self] event in
            guard let self else { return event }
            if event.type == .keyDown {
                return self.handleKey(event)
            }
            self.dismissIfOutside(event)
            return event
        }) {
            eventMonitors.append(local)
        }
        if let global = NSEvent.addGlobalMonitorForEvents(matching: mouseDown, handler: { [weak self] event in
            self?.dismissIfOutside(event)
        }) {
            eventMonitors.append(global)
        }
    }

    private func dismissIfOutside(_ event: NSEvent) {
        guard popover.isShown,
              let pickerWindow = popover.contentViewController?.view.window,
              event.window !== pickerWindow else { return }
        let point = event.window?.convertPoint(toScreen: event.locationInWindow) ?? event.locationInWindow
        if let button = statusItem.button, let window = button.window,
           window.convertToScreen(button.convert(button.bounds, to: nil)).contains(point) {
            return
        }
        if !pickerWindow.frame.contains(point) {
            trace("close requested: outside mouse-down")
            popover.close()
        }
    }

    func restore(_ entry: HistoryEntry) {
        guard let revision = writeSnapshot(entry.snapshot) else {
            trace("restore write failed")
            state.failedEntry = entry
            return
        }
        monitor.suppressRevision(revision)
        state.failedEntry = nil
        dismissAndReturnFocus(reason: "restore succeeded")
    }

    func popoverDidShow(_ notification: Notification) {
        trace("popover did show")
    }

    func popoverWillClose(_ notification: Notification) {
        trace("popover will close")
        eventMonitors.forEach(NSEvent.removeMonitor)
        eventMonitors.removeAll()
        hasActivated = false
        returnApp = nil
    }

    func popoverDidClose(_ notification: Notification) {
        trace("popover did close")
    }

    @objc private func applicationBecameActive(_ notification: Notification) {
        trace("app became active")
        if popover.isShown {
            takeKeyboardFocus()
        }
    }

    @objc private func applicationResignedActive(_ notification: Notification) {
        trace("app resigned active")
        if popover.isShown, hasActivated, !NSApp.isActive {
            trace("close requested: app resigned active")
            popover.close()
        }
    }

    private func takeKeyboardFocus() {
        hasActivated = NSApp.isActive
        popover.contentViewController?.view.window?.makeKey()
        trace("requested picker key window")
    }

    private func dismissAndReturnFocus(reason: String) {
        let app = returnApp
        trace("close requested: \(reason)")
        popover.close()
        if let app, !app.isTerminated {
            NSApp.yieldActivation(to: app)
            let requested = app.activate()
            trace("focus return pid=\(app.processIdentifier) accepted=\(requested)")
        }
    }

    @objc private func applicationActivated(_ notification: Notification) {
        rememberExternalApp(notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication)
    }

    private func rememberExternalApp(_ app: NSRunningApplication?) {
        if let app, app.processIdentifier != NSRunningApplication.current.processIdentifier {
            lastExternalApp = app
        }
    }

    @objc private func keyWindowChanged(_ notification: Notification) {
        trace(notification.name == NSWindow.didBecomeKeyNotification ? "window became key" : "window resigned key")
    }

    private func trace(_ event: @autoclosure () -> String) {
        guard traceEnabled else { return }
        let app = NSApp!
        let keyWindow = app.keyWindow
        let pickerWindow = popover.contentViewController?.viewIfLoaded?.window
        let frontPID = NSWorkspace.shared.frontmostApplication?.processIdentifier ?? 0
        let line = "[picker] \(ProcessInfo.processInfo.systemUptime) \(event()) active=\(app.isActive) frontPID=\(frontPID) originPID=\(returnApp?.processIdentifier ?? 0) shown=\(popover.isShown) keyWindow=\(keyWindow?.windowNumber ?? 0) pickerKey=\(pickerWindow != nil && keyWindow === pickerWindow)\n"
        FileHandle.standardError.write(Data(line.utf8))
    }

    private func handleKey(_ event: NSEvent) -> NSEvent? {
        guard popover.isShown, let window = popover.contentViewController?.view.window,
              (event.window ?? NSApp.keyWindow) === window,
              event.modifierFlags.intersection([.command, .control, .option, .shift]).isEmpty else {
            return event
        }

        switch event.keyCode {
        case 53: // Escape
            dismissAndReturnFocus(reason: "Escape")
        case 125: // Down
            state.moveSelection(by: 1)
        case 126: // Up
            state.moveSelection(by: -1)
        case 36, 76: // Return or keypad Enter
            guard window.firstResponder is NSTextView else { return event }
            if let entry = state.selectedEntry {
                restore(entry)
            }
        default:
            return event
        }
        return nil
    }
}

@MainActor
private final class PickerState: ObservableObject {
    @Published var query = ""
    @Published var selectedID: UUID?
    @Published var failedEntry: HistoryEntry?
    private(set) var entries: [HistoryEntry] = []

    var restoreError: String? {
        failedEntry.map { _ in "Couldn’t write to the clipboard. Try again." }
    }

    var matches: [HistoryEntry] {
        query.isEmpty ? entries : entries.filter { $0.text.localizedStandardContains(query) }
    }

    var selectedEntry: HistoryEntry? {
        matches.first { $0.id == selectedID }
    }

    func reset(entries: [HistoryEntry]) {
        self.entries = entries
        query = ""
        selectedID = entries.first?.id
        failedEntry = nil
    }

    func updateSelection() {
        if selectedEntry == nil {
            selectedID = matches.first?.id
        }
    }

    func moveSelection(by offset: Int) {
        let rows = matches
        guard !rows.isEmpty else { return }
        guard let index = rows.firstIndex(where: { $0.id == selectedID }) else {
            selectedID = rows.first?.id
            return
        }
        selectedID = rows[min(max(index + offset, 0), rows.count - 1)].id
    }
}

private struct PickerView: View {
    @ObservedObject var state: PickerState
    @ObservedObject var monitor: ClipboardMonitor
    let restore: (HistoryEntry) -> Void
    @FocusState private var searchFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            TextField("Search clipboard history", text: $state.query)
                .textFieldStyle(.roundedBorder)
                .focused($searchFocused)
                .onChange(of: state.query) { state.updateSelection() }
                .onSubmit {
                    if let entry = state.selectedEntry {
                        restore(entry)
                    }
                }

            if let reason = monitor.pausedReason {
                VStack(alignment: .leading, spacing: 4) {
                    Label("Capture paused", systemImage: "pause.circle")
                        .font(.headline)
                    Text(reason)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            if let error = state.restoreError, let failed = state.failedEntry {
                HStack {
                    Text(error)
                        .foregroundStyle(.red)
                        .fixedSize(horizontal: false, vertical: true)
                    Button("Retry") { restore(failed) }
                }
            }

            if state.matches.isEmpty {
                Text(state.entries.isEmpty ? "Clipboard history is empty" : "No matching items")
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 8)
            } else {
                results
            }

            HStack {
                SettingsLink {
                    Label("Settings", systemImage: "gear")
                }
                Button("Quit") {
                    NSApp.terminate(nil)
                }
            }
        }
        .padding(16)
        .frame(width: 340, alignment: .leading)
        .defaultFocus($searchFocused, true)
    }

    private var results: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 2) {
                    ForEach(state.matches, id: \.id) { entry in
                        row(entry)
                            .id(entry.id)
                    }
                }
            }
            .frame(height: min(CGFloat(state.matches.count) * 34, 238))
            .onChange(of: state.selectedID) {
                if let id = state.selectedID {
                    proxy.scrollTo(id)
                }
            }
        }
    }

    private func row(_ entry: HistoryEntry) -> some View {
        let selected = entry.id == state.selectedID
        let preview = String(entry.text.prefix(240))
        return Button {
            restore(entry)
        } label: {
            HStack(spacing: 8) {
                if let thumbnail = thumbnail(for: entry.snapshot) {
                    Image(decorative: thumbnail, scale: 1)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 48, height: 28)
                        .accessibilityHidden(true)
                }
                Text(preview)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, minHeight: 32, alignment: .leading)
            .padding(.horizontal, 8)
            .foregroundStyle(selected ? Color.white : Color.primary)
            .background(selected ? Color.accentColor : Color.clear, in: RoundedRectangle(cornerRadius: 5))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(preview)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func thumbnail(for snapshot: ClipboardSnapshot) -> CGImage? {
        let sourceOptions = [kCGImageSourceShouldCache: false] as CFDictionary
        // The longest edge supports a 48-point thumbnail on a 2x display.
        let thumbnailOptions = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 96
        ] as CFDictionary

        for item in snapshot.items {
            for type in ["public.png", "public.tiff"] {
                guard let data = item[type],
                      let source = CGImageSourceCreateWithData(data as CFData, sourceOptions),
                      let sourceType = CGImageSourceGetType(source),
                      sourceType as String == type,
                      let thumbnail = CGImageSourceCreateThumbnailAtIndex(source, 0, thumbnailOptions) else { continue }
                return thumbnail
            }
        }
        return nil
    }
}
