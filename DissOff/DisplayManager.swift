import AppKit
import CoreGraphics
import Observation

// API privée de CoreGraphics (utilisée aussi par BetterDisplay) pour activer/désactiver un écran.
@_silgen_name("CGSConfigureDisplayEnabled")
private func CGSConfigureDisplayEnabled(_ config: CGDisplayConfigRef?, _ display: CGDirectDisplayID, _ enabled: Bool) -> CGError

struct DisplayItem: Identifiable, Equatable {
    let id: CGDirectDisplayID
    var key: String         // identité stable (fabricant-modèle-série), survit aux redémarrages
    var name: String
    var isActive: Bool
    var isBuiltin: Bool
    var isMain: Bool
    var isMirrored: Bool
    var mirrorOf: CGDirectDisplayID? = nil   // écran recopié, si cet écran est en recopie
    var width: Int
    var height: Int
    var refreshRate: Double
    var isAvailable: Bool   // false : écran mémorisé mais plus branché

    var resolutionText: String {
        guard width > 0 else { return "—" }
        let hz = refreshRate > 0 ? " · \(Int(refreshRate.rounded())) Hz" : ""
        return "\(width) × \(height)\(hz)"
    }
}

private struct StoredDisplay: Codable { var id: UInt32; var name: String; var builtin: Bool; var key: String? }

@MainActor
@Observable
final class DisplayManager {
    static let shared = DisplayManager()

    private(set) var displays: [DisplayItem] = []
    var lastError: String?
    var reconnectOnQuit: Bool {
        didSet { UserDefaults.standard.set(reconnectOnQuit, forKey: "reconnectOnQuit") }
    }

    private var stored: [UInt32: StoredDisplay] = [:]
    private let storeKey = "knownDisplays"

    private init() {
        reconnectOnQuit = UserDefaults.standard.object(forKey: "reconnectOnQuit") as? Bool ?? true
        if let data = UserDefaults.standard.data(forKey: storeKey),
           let list = try? JSONDecoder().decode([StoredDisplay].self, from: data) {
            stored = Dictionary(uniqueKeysWithValues: list.map { ($0.id, $0) })
        }
        if let data = UserDefaults.standard.data(forKey: "shortcuts"),
           let sc = try? JSONDecoder().decode([String: Shortcut].self, from: data) { shortcuts = sc }
        reloadShortcuts()
        CGDisplayRegisterReconfigurationCallback({ _, flags, _ in
            if flags.contains(.beginConfigurationFlag) { return }
            DispatchQueue.main.async { DisplayManager.shared.refresh() }
        }, nil)
        refresh()
    }

    var activeCount: Int { displays.filter { $0.isActive }.count }
    var hasDisconnected: Bool { displays.contains { !$0.isActive && $0.isAvailable } }

    /// Au moins un écran doit rester actif : on compte les écrans réellement actifs côté système.
    func canDisconnect(_ d: DisplayItem) -> Bool { d.mirrorOf != nil || !(d.isActive && liveActiveCount <= 1) }

    private var liveActiveCount: Int { list(CGGetActiveDisplayList).count }

    func refresh() {
        let active = Set(list(CGGetActiveDisplayList))
        let online = list(CGGetOnlineDisplayList)
        let screens = Dictionary(uniqueKeysWithValues: NSScreen.screens.compactMap { s -> (CGDirectDisplayID, NSScreen)? in
            guard let n = s.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber else { return nil }
            return (n.uint32Value, s)
        })

        var items: [DisplayItem] = []
        for id in online {
            // Un écran en recopie est en ligne mais absent de la liste « active » : il reste connecté.
            let master = CGDisplayMirrorsDisplay(id)
            let mirrorOf: CGDirectDisplayID? = master == kCGNullDirectDisplay ? nil : master
            let isActive = active.contains(id) || mirrorOf != nil
            let builtin = CGDisplayIsBuiltin(id) != 0
            let name = screens[id]?.localizedName ?? stored[id]?.name ?? (builtin ? "Écran intégré" : "Écran \(id)")
            let mode = CGDisplayCopyDisplayMode(id)
            let key = Self.stableKey(id, builtin: builtin)
            items.append(DisplayItem(
                id: id, key: key, name: name, isActive: isActive, isBuiltin: builtin,
                isMain: CGDisplayIsMain(id) != 0, isMirrored: CGDisplayIsInMirrorSet(id) != 0, mirrorOf: mirrorOf,
                width: isActive ? (mode?.width ?? 0) : 0, height: isActive ? (mode?.height ?? 0) : 0,
                refreshRate: isActive ? (mode?.refreshRate ?? 0) : 0, isAvailable: true))
            if isActive { stored[id] = StoredDisplay(id: id, name: name, builtin: builtin, key: key) }
        }
        // Écrans désactivés qui ne sont plus listés par le système : on les garde pour pouvoir les rebrancher.
        for (id, s) in stored where !items.contains(where: { $0.id == id }) && disabledIDs.contains(id) {
            items.append(DisplayItem(id: id, key: s.key ?? "id-\(id)", name: s.name, isActive: false, isBuiltin: s.builtin, isMain: false,
                                     isMirrored: false, width: 0, height: 0, refreshRate: 0, isAvailable: true))
        }
        displays = items.sorted { ($0.isActive ? 0 : 1, $0.id) < ($1.isActive ? 0 : 1, $1.id) }
        persist()
    }

    /// Identifiants que nous avons nous-mêmes désactivés (pour les retrouver s'ils disparaissent de la liste).
    private var disabledIDs: Set<UInt32> {
        get { Set((UserDefaults.standard.array(forKey: "disabledIDs") as? [Int] ?? []).map { UInt32($0) }) }
        set { UserDefaults.standard.set(newValue.map(Int.init), forKey: "disabledIDs") }
    }

    /// Définit le mode d'un écran : `master` = recopie de cet écran, `nil` = affichage étendu.
    func setMirror(_ id: CGDirectDisplayID, of master: CGDirectDisplayID?) {
        lastError = nil
        var config: CGDisplayConfigRef?
        guard CGBeginDisplayConfiguration(&config) == .success else { lastError = "Configuration indisponible."; return }
        let err = CGConfigureDisplayMirrorOfDisplay(config, id, master ?? kCGNullDirectDisplay)
        guard err == .success else {
            CGCancelDisplayConfiguration(config)
            lastError = "Le système a refusé l’opération (code \(err.rawValue))."
            return
        }
        // .forSession : un redémarrage rétablit la disposition d'origine.
        let done = CGCompleteDisplayConfiguration(config, .forSession)
        if done != .success { lastError = "Échec de l’application (code \(done.rawValue))."; return }
        refresh()
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { self.refresh() }
    }

    func setEnabled(_ id: CGDirectDisplayID, _ enabled: Bool) {
        if !enabled {
            let active = list(CGGetActiveDisplayList)
            // Un écran en recopie n'est pas dans la liste « active » mais reste connecté.
            let mirroring = CGDisplayMirrorsDisplay(id) != kCGNullDirectDisplay
            guard active.contains(id) || mirroring else { refresh(); return }
            if !mirroring && active.count <= 1 {
                lastError = "Impossible de déconnecter le dernier écran actif : au moins un écran doit rester connecté."
                refresh()
                return
            }
        }
        lastError = nil
        var config: CGDisplayConfigRef?
        guard CGBeginDisplayConfiguration(&config) == .success else { lastError = "Configuration indisponible."; return }
        let err = CGSConfigureDisplayEnabled(config, id, enabled)
        guard err == .success else {
            CGCancelDisplayConfiguration(config)
            lastError = "Le système a refusé l’opération (code \(err.rawValue))."
            return
        }
        // .forSession : un redémarrage rétablit toujours les écrans.
        let done = CGCompleteDisplayConfiguration(config, .forSession)
        if done != .success { lastError = "Échec de l’application (code \(done.rawValue))."; return }
        var ids = disabledIDs
        if enabled { ids.remove(id) } else { ids.insert(id) }
        disabledIDs = ids
        refresh()
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { self.refresh() }
    }

    func toggle(_ d: DisplayItem) { setEnabled(d.id, !d.isActive) }

    /// Appelé par un raccourci global.
    func toggle(key: String) {
        refresh()
        guard let d = displays.first(where: { $0.key == key }) else { NSSound.beep(); return }
        toggle(d)
        if lastError != nil { NSSound.beep() }
    }

    static func stableKey(_ id: CGDirectDisplayID, builtin: Bool) -> String {
        if builtin { return "builtin" }
        return "\(CGDisplayVendorNumber(id))-\(CGDisplayModelNumber(id))-\(CGDisplaySerialNumber(id))"
    }

    // MARK: Raccourcis clavier

    private(set) var shortcuts: [String: Shortcut] = [:]

    func setShortcut(_ sc: Shortcut?, for key: String) {
        if let sc, let other = shortcuts.first(where: { $0.key != key && $0.value == sc }) {
            let name = displays.first(where: { $0.key == other.key })?.name ?? "un autre écran"
            lastError = "\(sc.display) est déjà utilisé par « \(name) »."
            NSSound.beep(); return
        }
        lastError = nil
        shortcuts[key] = sc
        if let data = try? JSONEncoder().encode(shortcuts) { UserDefaults.standard.set(data, forKey: "shortcuts") }
        reloadShortcuts()
    }

    func reloadShortcuts() { HotKeyCenter.shared.register(shortcuts) }

    func reconnectAll() {
        for d in displays where !d.isActive { setEnabled(d.id, true) }
    }

    func applicationWillTerminate() {
        if reconnectOnQuit { reconnectAll() }
    }

    private func persist() {
        let known = disabledIDs
        let shown = Set(displays.map(\.id))
        stored = stored.filter { known.contains($0.key) || shown.contains($0.key) }
        if let data = try? JSONEncoder().encode(Array(stored.values)) {
            UserDefaults.standard.set(data, forKey: storeKey)
        }
    }

    private func list(_ f: (UInt32, UnsafeMutablePointer<CGDirectDisplayID>?, UnsafeMutablePointer<UInt32>?) -> CGError) -> [CGDirectDisplayID] {
        var count: UInt32 = 0
        _ = f(0, nil, &count)
        guard count > 0 else { return [] }
        var ids = [CGDirectDisplayID](repeating: 0, count: Int(count))
        _ = f(count, &ids, &count)
        return Array(ids.prefix(Int(count)))
    }
}

enum AppInfo {
    static var version: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0" }
    static var build: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1" }
    static var label: String { "Version \(version) · Build \(build)" }
}
