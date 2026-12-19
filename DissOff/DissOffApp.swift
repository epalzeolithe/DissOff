import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    /// Fenêtre « classique » de l'app (hors panneau de la barre des menus, popovers, etc.).
    private static func isAppWindow(_ w: NSWindow) -> Bool {
        !(w is NSPanel) && w.styleMask.contains(.titled) && w.canBecomeMain
    }

    /// Icône du Dock visible uniquement tant qu'une fenêtre de l'app est ouverte.
    private func updateDockPolicy() {
        let hasWindow = NSApp.windows.contains { Self.isAppWindow($0) && ($0.isVisible || $0.isMiniaturized) }
        let wanted: NSApplication.ActivationPolicy = hasWindow ? .regular : .accessory
        guard NSApp.activationPolicy() != wanted else { return }
        NSApp.setActivationPolicy(wanted)
        if hasWindow { NSApp.activate(ignoringOtherApps: true) }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let nc = NotificationCenter.default
        for name in [NSWindow.didBecomeKeyNotification, NSWindow.didBecomeMainNotification,
                     NSWindow.willCloseNotification, NSWindow.didMiniaturizeNotification,
                     NSWindow.didDeminiaturizeNotification] {
            nc.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                // Après la fin de la fermeture : la fenêtre n'est alors plus visible.
                DispatchQueue.main.async { MainActor.assumeIsolated { self?.updateDockPolicy() } }
            }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        MainActor.assumeIsolated { DisplayManager.shared.applicationWillTerminate() }
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
}

@main
struct DissOffApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @State private var manager = DisplayManager.shared

    var body: some Scene {
        // Fenêtre unique ; un lien dissoff:// (avec ou sans chemin/paramètre) l’ouvre simplement.
        Window("DissOff", id: "main") {
            ContentView()
                .environment(manager)
                .onOpenURL { _ in NSApp.activate(ignoringOtherApps: true) }
        }
        .handlesExternalEvents(matching: ["*"])
        .windowResizability(.contentSize)
        .defaultSize(width: 460, height: 560)

        MenuBarExtra("DissOff", systemImage: manager.hasDisconnected ? "display.trianglebadge.exclamationmark" : "display.2") {
            MenuPanel().environment(manager)
        }
        .menuBarExtraStyle(.window)
    }
}

