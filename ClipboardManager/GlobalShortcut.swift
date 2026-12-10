import AppKit
import Carbon

struct Shortcut: Codable, Equatable {
    let keyCode: UInt32
    let modifiers: UInt32
    let keyLabel: String

    static let defaultValue = Shortcut(
        keyCode: UInt32(kVK_ANSI_C), modifiers: UInt32(cmdKey | shiftKey), keyLabel: "C"
    )

    var label: String {
        let symbols = [(controlKey, "⌃"), (optionKey, "⌥"), (shiftKey, "⇧"), (cmdKey, "⌘")]
        return symbols.compactMap { modifiers & UInt32($0.0) == 0 ? nil : $0.1 }.joined() + keyLabel
    }

    init?(event: NSEvent) {
        let flags = event.modifierFlags
        guard !flags.intersection([.command, .control, .option]).isEmpty else { return nil }
        let modifiers = [(.control, controlKey), (.option, optionKey), (.shift, shiftKey), (.command, cmdKey)]
            as [(NSEvent.ModifierFlags, Int)]
        let mask = modifiers.reduce(UInt32(0)) { mask, pair in
            flags.contains(pair.0) ? mask | UInt32(pair.1) : mask
        }
        guard let label = Self.keyLabel(for: event) else { return nil }
        self.init(keyCode: UInt32(event.keyCode), modifiers: mask, keyLabel: label)
    }

    private init(keyCode: UInt32, modifiers: UInt32, keyLabel: String) {
        self.keyCode = keyCode
        self.modifiers = modifiers
        self.keyLabel = keyLabel
    }

    private static func keyLabel(for event: NSEvent) -> String? {
        switch Int(event.keyCode) {
        case kVK_Space: return "Space"
        case kVK_Return, kVK_ANSI_KeypadEnter: return "↩"
        case kVK_Tab: return "⇥"
        case kVK_Delete: return "⌫"
        case kVK_ForwardDelete: return "⌦"
        case kVK_LeftArrow: return "←"
        case kVK_RightArrow: return "→"
        case kVK_UpArrow: return "↑"
        case kVK_DownArrow: return "↓"
        default:
            guard let characters = event.characters(byApplyingModifiers: []), !characters.isEmpty,
                  characters.rangeOfCharacter(from: .controlCharacters) == nil else { return nil }
            if let scalar = characters.unicodeScalars.first,
               (NSF1FunctionKey...NSF20FunctionKey).contains(Int(scalar.value)) {
                return "F\(Int(scalar.value) - NSF1FunctionKey + 1)"
            }
            return characters.uppercased()
        }
    }
}

@MainActor
final class GlobalShortcutRegistration {
    private static let signature: OSType = 0x434C504D // CLPM

    private let onPress: () -> Void
    private var handler: EventHandlerRef?
    private var registration: EventHotKeyRef?
    private var currentShortcut: Shortcut?
    private var currentID: UInt32 = 0

    init(onPress: @escaping () -> Void) {
        self.onPress = onPress
        var eventType = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, event, context in
            guard let event, let context else { return OSStatus(eventNotHandledErr) }
            var id = EventHotKeyID()
            let result = GetEventParameter(
                event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                nil, MemoryLayout<EventHotKeyID>.size, nil, &id
            )
            guard result == noErr else { return result }
            let owner = Unmanaged<GlobalShortcutRegistration>.fromOpaque(context).takeUnretainedValue()
            return MainActor.assumeIsolated { owner.handle(id) }
        }, 1, &eventType, Unmanaged.passUnretained(self).toOpaque(), &handler)
    }

    func replace(with shortcut: Shortcut) -> Bool {
        guard handler != nil else { return false }
        if let currentShortcut,
           currentShortcut.keyCode == shortcut.keyCode, currentShortcut.modifiers == shortcut.modifiers {
            return true
        }

        let nextID = currentID &+ 1
        var replacement: EventHotKeyRef?
        let status = RegisterEventHotKey(
            shortcut.keyCode, shortcut.modifiers,
            EventHotKeyID(signature: Self.signature, id: nextID),
            GetApplicationEventTarget(), OptionBits(kEventHotKeyExclusive), &replacement
        )
        guard status == noErr, let replacement else { return false }

        if let registration, UnregisterEventHotKey(registration) != noErr {
            UnregisterEventHotKey(replacement)
            return false
        }
        registration = replacement
        currentShortcut = shortcut
        currentID = nextID
        return true
    }

    func invalidate() {
        if let registration { UnregisterEventHotKey(registration) }
        if let handler { RemoveEventHandler(handler) }
        registration = nil
        handler = nil
        currentShortcut = nil
    }

    private func handle(_ id: EventHotKeyID) -> OSStatus {
        guard id.signature == Self.signature, id.id == currentID, registration != nil else {
            return OSStatus(eventNotHandledErr)
        }
        onPress()
        return noErr
    }
}
