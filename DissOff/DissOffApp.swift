import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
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

