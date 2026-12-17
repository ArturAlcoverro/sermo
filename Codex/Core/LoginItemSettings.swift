import Combine
import ServiceManagement

/// ServiceManagement espera una respuesta de macOS incluso al leer el estado.
/// El actor serializa esas consultas y los cambios fuera del hilo de la interfaz.
private actor LoginItemService {
    func update(_ requested: Bool?) -> LoginItemSettings.Result {
        let app = SMAppService.mainApp
        var message: String?
        do {
            if let requested {
                if requested { try app.register() }
                else { try app.unregister() }
            }
        } catch { message = error.localizedDescription }
        let status = app.status
        return .init(enabled: status == .enabled, needsApproval: status == .requiresApproval, error: message)
    }
}

@MainActor
final class LoginItemSettings: ObservableObject {
    struct Result: Sendable {
        let enabled: Bool
        let needsApproval: Bool
        let error: String?
    }

    @Published private(set) var enabled: Bool?
    @Published private(set) var saving = false
    @Published private(set) var error: String?

    private let update: @Sendable (Bool?) async -> Result
    private var operation: Task<Void, Never>?

    init(update: (@Sendable (Bool?) async -> Result)? = nil) {
        let service = LoginItemService()
        self.update = update ?? { await service.update($0) }
    }

    func refresh() {
        guard operation == nil else { return }
        perform(nil)
    }

    func setEnabled(_ value: Bool) {
        guard !saving, let enabled, enabled != value else { return }
        // Al volver a la ventana puede quedar una lectura anterior en curso.
        // La elección del usuario prevalece aunque esa lectura termine después.
        operation?.cancel()
        saving = true
        self.enabled = value
        error = nil
        perform(value)
    }

    private func perform(_ requested: Bool?) {
        operation = Task {
            let result = await update(requested)
            guard !Task.isCancelled else { return }
            operation = nil
            if enabled != result.enabled { enabled = result.enabled }
            if error != result.error { error = result.error }
            if saving { saving = false }
            if requested == true && result.needsApproval {
                SMAppService.openSystemSettingsLoginItems()
            }
        }
    }
}
