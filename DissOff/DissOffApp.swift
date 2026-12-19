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

        MenuBarExtra("DissOff", systemImage: "display.2") {
            MenuContent().environment(manager)
        }
        .menuBarExtraStyle(.menu)
    }
}

struct MenuContent: View {
    @Environment(DisplayManager.self) private var manager
    @Environment(\.openWindow) private var openWindow
    private let login = LoginItem.shared

    var body: some View {
        ForEach(manager.displays) { d in
            Button {
                manager.toggle(d)
            } label: {
                Label("\(d.name) — \(d.isActive ? "Connecté" : "Déconnecté")",
                      systemImage: d.isActive ? "checkmark.circle.fill" : "circle")
            }
            .disabled(d.isActive && !manager.canDisconnect(d))
        }
        Divider()
        Button("Tout reconnecter") { manager.reconnectAll() }.disabled(!manager.hasDisconnected)
        Button("Ouvrir DissOff") {
            openWindow(id: "main"); NSApp.activate(ignoringOtherApps: true)
        }
        Divider()
        Toggle("Ouvrir à l’ouverture de session", isOn: Binding(get: { login.isEnabled }, set: { login.set($0) }))
        Text(AppInfo.label)
        Button("Quitter") { NSApp.terminate(nil) }.keyboardShortcut("q")
    }
}
