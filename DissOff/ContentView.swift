import SwiftUI

struct ContentView: View {
    @Environment(DisplayManager.self) private var manager
    private let login = LoginItem.shared

    var body: some View {
        @Bindable var manager = manager
        VStack(spacing: 0) {
            header
            ScrollView {
                VStack(spacing: 10) {
                    ForEach(manager.displays) { DisplayCard(display: $0) }
                    if manager.displays.isEmpty {
                        ContentUnavailableView("Aucun écran", systemImage: "display.trianglebadge.exclamationmark")
                    }
                }
                .padding(20)
            }
            if let error = manager.lastError {
                Label(error, systemImage: "exclamationmark.triangle.fill")
                    .font(.callout).foregroundStyle(.orange)
                    .padding(.horizontal, 20).padding(.bottom, 8)
            }
            footer(reconnect: $manager.reconnectOnQuit)
        }
        .frame(minWidth: 420, idealWidth: 460, minHeight: 420, idealHeight: 560)
        .background(.background)
    }

    private var header: some View {
        HStack(spacing: 14) {
            Image(systemName: "display.2")
                .font(.system(size: 26, weight: .medium))
                .foregroundStyle(.white)
                .frame(width: 52, height: 52)
                .background(LinearGradient(colors: [.indigo, .blue], startPoint: .topLeading, endPoint: .bottomTrailing),
                            in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text("DissOff").font(.title2.bold())
                Text("\(manager.activeCount) écran\(manager.activeCount > 1 ? "s" : "") actif\(manager.activeCount > 1 ? "s" : "")")
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button("Tout reconnecter", systemImage: "arrow.triangle.2.circlepath") { manager.reconnectAll() }
                .buttonStyle(.glass)
                .disabled(!manager.hasDisconnected)
        }
        .padding(20)
    }

    private func footer(reconnect: Binding<Bool>) -> some View {
        VStack(spacing: 8) {
            Divider()
            VStack(alignment: .leading, spacing: 6) {
                Toggle("Reconnecter les écrans en quittant", isOn: reconnect)
                Toggle("Ouvrir à l’ouverture de session", isOn: Binding(get: { login.isEnabled }, set: { login.set($0) }))
                if let e = login.error { Text(e).font(.caption).foregroundStyle(.orange) }
            }
            .toggleStyle(.switch).controlSize(.small)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 20)
            HStack {
                Text(AppInfo.label).font(.caption).foregroundStyle(.secondary).monospacedDigit()
                Spacer()
                Button("Fermer la fenêtre") { NSApp.keyWindow?.close() }
                    .keyboardShortcut("w")
                Button("Quitter DissOff", systemImage: "power") { NSApp.terminate(nil) }
                    .buttonStyle(.glassProminent).tint(.red)
                    .keyboardShortcut("q")
            }
            .padding(.horizontal, 20).padding(.bottom, 12)
        }
    }
}

struct DisplayCard: View {
    @Environment(DisplayManager.self) private var manager
    let display: DisplayItem

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: display.isBuiltin ? "laptopcomputer" : "display")
                .font(.title2)
                .foregroundStyle(display.isActive ? Color.green : Color.red)
                .frame(width: 40)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(display.name).font(.headline)
                    if display.isMain { badge("Principal", .blue) }
                    if display.isMirrored { badge("Miroir", .purple) }
                }
                ShortcutRecorder(displayKey: display.key).padding(.top, 2)
                if !display.isBuiltin && display.isActive { DisplayModePicker(display: display) }
                HStack(spacing: 8) {
                    StatusPill(active: display.isActive)
                    if display.isActive {
                        Text(display.resolutionText).font(.subheadline).foregroundStyle(.secondary).monospacedDigit()
                    }
                }
            }
            Spacer()
            Toggle("", isOn: Binding(get: { display.isActive }, set: { manager.setEnabled(display.id, $0) }))
                .toggleStyle(.switch).labelsHidden()
                .disabled(display.isActive && !manager.canDisconnect(display))
        }
        .padding(14)
        .opacity(display.isActive ? 1 : 0.65)
        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .animation(.snappy, value: display.isActive)
    }

    private func badge(_ text: String, _ color: Color) -> some View {
        Text(text).font(.caption2.weight(.semibold))
            .padding(.horizontal, 6).padding(.vertical, 2)
            .background(color.opacity(0.18), in: Capsule()).foregroundStyle(color)
    }
}
