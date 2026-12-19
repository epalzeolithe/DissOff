import AppKit
import Carbon.HIToolbox
import SwiftUI

/// Raccourci clavier global : code de touche + modificateurs Carbon.
struct Shortcut: Codable, Equatable {
    var keyCode: UInt32
    var modifiers: UInt32   // cmdKey | shiftKey | optionKey | controlKey
    var label: String       // touche telle qu'affichée (ex. « 1 », « F5 », « ← »)

    var display: String {
        var s = ""
        if modifiers & UInt32(controlKey) != 0 { s += "⌃" }
        if modifiers & UInt32(optionKey) != 0 { s += "⌥" }
        if modifiers & UInt32(shiftKey) != 0 { s += "⇧" }
        if modifiers & UInt32(cmdKey) != 0 { s += "⌘" }
        return s + label
    }

    /// Construit un raccourci depuis un événement clavier ; nil si aucun modificateur (⌘ ⌃ ⌥).
    init?(event: NSEvent) {
        var m: UInt32 = 0
        let f = event.modifierFlags
        if f.contains(.command) { m |= UInt32(cmdKey) }
        if f.contains(.option) { m |= UInt32(optionKey) }
        if f.contains(.control) { m |= UInt32(controlKey) }
        if f.contains(.shift) { m |= UInt32(shiftKey) }
        guard m & UInt32(cmdKey | optionKey | controlKey) != 0 else { return nil }
        keyCode = UInt32(event.keyCode)
        modifiers = m
        label = Shortcut.keyLabel(event)
    }

    private static func keyLabel(_ e: NSEvent) -> String {
        let special: [Int: String] = [
            kVK_Space: "Espace", kVK_Return: "↩", kVK_Tab: "⇥", kVK_LeftArrow: "←", kVK_RightArrow: "→",
            kVK_UpArrow: "↑", kVK_DownArrow: "↓", kVK_F1: "F1", kVK_F2: "F2", kVK_F3: "F3", kVK_F4: "F4",
            kVK_F5: "F5", kVK_F6: "F6", kVK_F7: "F7", kVK_F8: "F8", kVK_F9: "F9", kVK_F10: "F10",
            kVK_F11: "F11", kVK_F12: "F12"]
        if let s = special[Int(e.keyCode)] { return s }
        let c = (e.charactersIgnoringModifiers ?? "").uppercased()
        return c.isEmpty ? "Touche \(e.keyCode)" : c
    }
}

/// Enregistrement des raccourcis globaux (Carbon : aucune autorisation requise).
@MainActor
final class HotKeyCenter {
    static let shared = HotKeyCenter()
    private var refs: [EventHotKeyRef] = []
    private var keys: [UInt32: String] = [:]   // id du raccourci → clé stable de l'écran
    private var handlerInstalled = false

    func register(_ shortcuts: [String: Shortcut]) {
        unregisterAll()
        installHandlerIfNeeded()
        var n: UInt32 = 0
        for (displayKey, sc) in shortcuts {
            n += 1
            var ref: EventHotKeyRef?
            let hkID = EventHotKeyID(signature: OSType(0x44495346) /* DISF */, id: n)
            if RegisterEventHotKey(sc.keyCode, sc.modifiers, hkID, GetApplicationEventTarget(), 0, &ref) == noErr, let ref {
                refs.append(ref); keys[n] = displayKey
            }
        }
    }

    func unregisterAll() {
        refs.forEach { UnregisterEventHotKey($0) }
        refs.removeAll(); keys.removeAll()
    }

    private func installHandlerIfNeeded() {
        guard !handlerInstalled else { return }
        handlerInstalled = true
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, event, _ in
            var hkID = EventHotKeyID()
            GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                              nil, MemoryLayout<EventHotKeyID>.size, nil, &hkID)
            let id = hkID.id
            DispatchQueue.main.async {
                if let key = HotKeyCenter.shared.keys[id] { DisplayManager.shared.toggle(key: key) }
            }
            return noErr
        }, 1, &spec, nil, nil)
    }
}

/// Bouton d'enregistrement : clic → appuyer sur la combinaison ; Échap annule, ⌫ efface.
struct ShortcutRecorder: View {
    @Environment(DisplayManager.self) private var manager
    let displayKey: String
    @State private var recording = false
    @State private var monitor: Any?

    var body: some View {
        let current = manager.shortcuts[displayKey]
        HStack(spacing: 6) {
            Button {
                recording ? stop() : start()
            } label: {
                Text(recording ? "Tapez la combinaison…" : (current?.display ?? "Enregistrer un raccourci"))
                    .font(.system(.callout, design: .rounded, weight: .medium))
                    .monospacedDigit()
                    .frame(minWidth: 150)
            }
            .buttonStyle(.glass)
            .tint(recording ? .orange : nil)
            if current != nil && !recording {
                Button("Effacer", systemImage: "xmark.circle.fill") { manager.setShortcut(nil, for: displayKey) }
                    .labelStyle(.iconOnly).buttonStyle(.plain).foregroundStyle(.secondary)
                    .help("Effacer le raccourci")
            }
        }
        .onDisappear { stop() }
    }

    private func start() {
        recording = true
        HotKeyCenter.shared.unregisterAll()   // pour que les raccourcis existants n'interceptent pas la saisie
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { e in
            switch Int(e.keyCode) {
            case kVK_Escape: stop()
            case kVK_Delete, kVK_ForwardDelete: manager.setShortcut(nil, for: displayKey); stop()
            default:
                if let sc = Shortcut(event: e) { manager.setShortcut(sc, for: displayKey); stop() }
                else { manager.lastError = "Le raccourci doit contenir ⌘, ⌃ ou ⌥."; NSSound.beep() }
            }
            return nil
        }
    }

    private func stop() {
        if let m = monitor { NSEvent.removeMonitor(m); monitor = nil }
        if recording { recording = false; manager.reloadShortcuts() }
    }
}
