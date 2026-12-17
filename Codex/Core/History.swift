import Foundation
import Combine

struct Transcript: Identifiable, Codable, Equatable {
    var id = UUID()
    var date = Date()
    let text: String
    let seconds: Double
}

@MainActor
final class History: ObservableObject {
    static let shared = History()
    @Published private(set) var items: [Transcript] = []
    @Published private(set) var failure = false
    private let file: URL
    private let settings: UserDefaults

    init(settings: UserDefaults = .standard, file: URL = URL.applicationSupportDirectory
        .appending(path: "Sermo Codex/history.json")) {
        self.settings = settings
        self.file = file
        guard FileManager.default.fileExists(atPath: file.path) else { return }
        do {
            items = try JSONDecoder().decode([Transcript].self, from: Data(contentsOf: file))
            prune()
        } catch { failure = true }
    }

    func add(_ item: Transcript) {
        guard settings.integer(forKey: PrefKey.historyDays) > 0 else { return }
        items.insert(item, at: 0)
        prune(forceSave: true)
    }

    func remove(_ item: Transcript) {
        items.removeAll { $0.id == item.id }
        save()
    }

    func clear() {
        items.removeAll()
        save()
    }

    func prune(forceSave: Bool = false, now: Date = Date()) {
        let days = settings.integer(forKey: PrefKey.historyDays)
        let count = items.count
        items = Array(items.filter { days > 0 && now.timeIntervalSince($0.date) < Double(days) * 86400 }.prefix(200))
        if forceSave || items.count != count { save() }
    }

    private func save() {
        let fm = FileManager.default
        do {
            if items.isEmpty {
                if fm.fileExists(atPath: file.path) { try fm.removeItem(at: file) }
            } else {
                try fm.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true,
                                       attributes: [.posixPermissions: 0o700])
                try JSONEncoder().encode(items).write(to: file, options: .atomic)
                try fm.setAttributes([.posixPermissions: 0o600], ofItemAtPath: file.path)
            }
            failure = false
        } catch { failure = true }
    }
}
