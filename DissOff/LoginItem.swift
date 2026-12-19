import ServiceManagement
import Observation

/// Démarrage à l'ouverture de session (SMAppService).
@MainActor
@Observable
final class LoginItem {
    static let shared = LoginItem()
    private(set) var isEnabled = SMAppService.mainApp.status == .enabled
    var error: String?

    func set(_ on: Bool) {
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            error = nil
        } catch {
            self.error = "Démarrage à l’ouverture de session impossible : \(error.localizedDescription)"
        }
        isEnabled = SMAppService.mainApp.status == .enabled
    }
    func refresh() { isEnabled = SMAppService.mainApp.status == .enabled }
}
