import FluidAudio
import Foundation

/// Un modelo descargable: de voz a texto (FluidAudio) o un LLM MLX de Hugging Face.
enum ModelItem: Hashable {
    case speech(SpeechModelOption)
    case mlx(String)
}

/// Qué modelos están en disco, cuánto ocupan y cómo borrarlos.
enum ModelStorage {
    static func isDownloaded(_ item: ModelItem) -> Bool {
        switch item {
        case .speech(let option):
            let version = option.asrVersion
            return AsrModels.modelsExist(at: AsrModels.defaultCacheDirectory(for: version), version: version)
        case .mlx(let id): return snapshot(for: id) != nil
        }
    }

    static func snapshot(for id: String) -> URL? {
        let repo = hubRepoDirectory(for: id)
        let snapshots = repo.appendingPathComponent("snapshots", isDirectory: true)
        let revisions = (try? FileManager.default.contentsOfDirectory(
            at: snapshots, includingPropertiesForKeys: nil)) ?? []
        let main = try? String(contentsOf: repo.appendingPathComponent("refs/main"), encoding: .utf8)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if let latest = revisions.first(where: { $0.lastPathComponent == main }), isCompleteSnapshot(latest) {
            return latest
        }
        return revisions.first(where: isCompleteSnapshot)
    }

    static func moveToTrash(_ item: ModelItem) throws {
        let url = directory(for: item)
        try FileManager.default.trashItem(at: url, resultingItemURL: nil)
    }

    /// Bytes que ocupa en disco (incluye los blobs de la caché de Hugging Face).
    static func diskSize(_ item: ModelItem) -> Int64 {
        let keys: [URLResourceKey] = [.totalFileAllocatedSizeKey, .isRegularFileKey]
        guard let files = FileManager.default.enumerator(at: directory(for: item), includingPropertiesForKeys: keys)
        else { return 0 }
        var total: Int64 = 0
        for case let url as URL in files {
            guard let values = try? url.resourceValues(forKeys: Set(keys)), values.isRegularFile == true else { continue }
            total += Int64(values.totalFileAllocatedSize ?? 0)
        }
        return total
    }

    /// Repos de `mlx-community` descargados por completo en la caché de Hugging Face.
    static func downloadedMLXModelIds() -> [String] {
        let folders = (try? FileManager.default.contentsOfDirectory(atPath: hubDirectory.path)) ?? []
        return folders
            .filter { $0.hasPrefix("models--mlx-community--") }
            .map { String($0.dropFirst("models--".count)).replacingOccurrences(of: "--", with: "/") }
            .filter { isDownloaded(.mlx($0)) }
            .sorted()
    }

    // MARK: - Rutas

    private static func directory(for item: ModelItem) -> URL {
        switch item {
        case .speech(let option): AsrModels.defaultCacheDirectory(for: option.asrVersion)
        case .mlx(let id): hubRepoDirectory(for: id)
        }
    }

    /// Misma ubicación que usa el cliente de Hugging Face: `HF_HUB_CACHE`, `HF_HOME/hub` o `~/.cache/huggingface/hub`.
    private static var hubDirectory: URL {
        let env = ProcessInfo.processInfo.environment
        if let cache = env["HF_HUB_CACHE"] { return URL(fileURLWithPath: cache, isDirectory: true) }
        if let home = env["HF_HOME"] {
            return URL(fileURLWithPath: home, isDirectory: true).appendingPathComponent("hub", isDirectory: true)
        }
        return FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".cache/huggingface/hub", isDirectory: true)
    }

    private static func hubRepoDirectory(for id: String) -> URL {
        hubDirectory.appendingPathComponent("models--" + id.replacingOccurrences(of: "/", with: "--"), isDirectory: true)
    }

    /// Completo = tiene `config.json` y todos los pesos `.safetensors` (si hay índice, todos los que lista).
    private static func isCompleteSnapshot(_ directory: URL) -> Bool {
        let fm = FileManager.default
        guard fm.fileExists(atPath: directory.appendingPathComponent("config.json").path) else { return false }
        let index = directory.appendingPathComponent("model.safetensors.index.json")
        if let data = try? Data(contentsOf: index),
           let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let weightMap = json["weight_map"] as? [String: String]
        {
            return Set(weightMap.values).allSatisfy {
                fm.fileExists(atPath: directory.appendingPathComponent($0).path)
            }
        }
        // `fileExists` sigue los enlaces simbólicos de la caché: un blob a medias no cuenta.
        return fm.fileExists(atPath: directory.appendingPathComponent("model.safetensors").path)
    }
}
