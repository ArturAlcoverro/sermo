import FluidAudio
import Foundation

/// Descargas de modelos iniciadas desde Ajustes. Son independientes del modelo en uso: descargar no lo
/// activa y cambiar de modelo no cancela nada. Una descarga solo se para con su botón de cancelar.
@MainActor
final class ModelDownloads: ObservableObject {
    static let shared = ModelDownloads()

    /// Progreso (0…1) de cada descarga en curso.
    @Published private(set) var progress: [ModelItem: Double] = [:]
    @Published private(set) var errors: [ModelItem: String] = [:]
    /// Se incrementa cada vez que cambia lo que hay en disco, para que la UI lo vuelva a leer.
    @Published private(set) var diskRevision = 0

    private var tasks: [ModelItem: Task<Void, Never>] = [:]

    func isDownloading(_ item: ModelItem) -> Bool { tasks[item] != nil }

    var downloadingMLXModelIds: [String] {
        tasks.keys.compactMap { if case .mlx(let id) = $0 { id } else { nil } }
    }

    func download(_ item: ModelItem) {
        guard tasks[item] == nil else { return }
        errors[item] = nil
        progress[item] = 0
        tasks[item] = Task {
            do {
                switch item {
                case .speech(let option):
                    try await AsrModels.download(version: option.asrVersion) { p in
                        Task { @MainActor in self.report(item, p.fractionCompleted) }
                    }
                case .mlx(let id):
                    try await MLXCorrector.download(modelId: id) { fraction in
                        Task { @MainActor in self.report(item, fraction) }
                    }
                }
            } catch {
                if !Task.isCancelled { errors[item] = error.localizedDescription }
            }
            // La caché puede ser compartida. No borrar archivos de otras descargas al cancelar.
            tasks[item] = nil
            progress[item] = nil
            diskRevision += 1
        }
    }

    func cancel(_ item: ModelItem) {
        tasks[item]?.cancel()
    }

    func delete(_ item: ModelItem) {
        guard tasks[item] == nil else { return }
        do {
            try ModelStorage.moveToTrash(item)
            errors[item] = nil
            diskRevision += 1
        } catch { errors[item] = error.localizedDescription }
    }

    private func report(_ item: ModelItem, _ fraction: Double) {
        guard tasks[item] != nil else { return }
        progress[item] = fraction
    }
}
