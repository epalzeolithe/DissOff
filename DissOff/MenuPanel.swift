import SwiftUI

/// Pastille d'état : verte (connecté) ou rouge (déconnecté), avec halo.
struct StatusDot: View {
    let active: Bool
    var body: some View {
        let color: Color = active ? .green : .red
        Circle().fill(color.gradient)
            .frame(width: 10, height: 10)
            .shadow(color: color.opacity(0.9), radius: 4)
            .overlay(Circle().strokeBorder(.white.opacity(0.35), lineWidth: 0.5))
    }
}

struct StatusPill: View {
    let active: Bool
    var body: some View {
        let color: Color = active ? .green : .red
        HStack(spacing: 5) {
            StatusDot(active: active)
            Text(active ? "Connecté" : "Déconnecté").font(.caption.weight(.semibold))
        }
        .foregroundStyle(color)
        .padding(.horizontal, 8).padding(.vertical, 3)
        .background(color.opacity(0.16), in: Capsule())
        .overlay(Capsule().strokeBorder(color.opacity(0.35), lineWidth: 0.5))
    }
}

struct MenuPanel: View {
    @Environment(DisplayManager.self) private var manager
    @Environment(\.openWindow) private var openWindow
    private let login = LoginItem.shared

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Text("DissOff").font(.headline)
                Spacer()
                Text("\(manager.activeCount)/\(manager.displays.count) actif\(manager.activeCount > 1 ? "s" : "")")
                    .font(.caption).foregroundStyle(.secondary).monospacedDigit()
            }

            VStack(spacing: 8) {
                ForEach(manager.displays) { d in row(d) }
                if manager.displays.isEmpty { Text("Aucun écran").foregroundStyle(.secondary) }
            }

            if let e = manager.lastError {
                Label(e, systemImage: "exclamationmark.triangle.fill").font(.caption).foregroundStyle(.orange)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            Divider()
            Toggle("Ouvrir à l’ouverture de session", isOn: Binding(get: { login.isEnabled }, set: { login.set($0) }))
                .toggleStyle(.switch).controlSize(.small)
                .frame(maxWidth: .infinity, alignment: .leading)

            HStack(spacing: 8) {
                Button("Tout reconnecter", systemImage: "arrow.triangle.2.circlepath") { manager.reconnectAll() }
                    .disabled(!manager.hasDisconnected)
                Button("Ouvrir", systemImage: "macwindow") {
                    openWindow(id: "main"); NSApp.activate(ignoringOtherApps: true)
                }
                Spacer()
                Button("Quitter", systemImage: "power") { NSApp.terminate(nil) }.tint(.red)
            }
            .buttonStyle(.glass).controlSize(.small)

            Text(AppInfo.label).font(.caption2).foregroundStyle(.secondary).monospacedDigit()
        }
        .padding(14)
        .frame(width: 330)
    }

    private func row(_ d: DisplayItem) -> some View {
        let color: Color = d.isActive ? .green : .red
        return HStack(spacing: 10) {
            Image(systemName: d.isBuiltin ? "laptopcomputer" : "display")
                .font(.title3).foregroundStyle(color).frame(width: 26)
            Text(d.name).font(.subheadline.weight(.medium)).lineLimit(1)
            Spacer(minLength: 4)
            if let sc = manager.shortcuts[d.key] {
                Text(sc.display).font(.caption.monospaced()).foregroundStyle(.secondary)
                    .padding(.horizontal, 6).padding(.vertical, 2)
                    .background(.quaternary, in: RoundedRectangle(cornerRadius: 5))
            }
            Toggle("", isOn: Binding(get: { d.isActive }, set: { manager.setEnabled(d.id, $0) }))
                .toggleStyle(.switch).labelsHidden().controlSize(.small)
                .disabled(d.isActive && !manager.canDisconnect(d))
        }
        .padding(10)
        .background(color.opacity(0.22), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .glassEffect(.regular.tint(color.opacity(0.25)), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .animation(.snappy, value: d.isActive)
    }
}
