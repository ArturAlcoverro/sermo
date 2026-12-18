import Foundation

enum PrefKey {
    static let dictionaryTerms = "dictionaryTerms"
    static let dictionary = "dictionary"
    static let language = "language"
    static let localLanguage = "localLanguage"
    static let preview = "preview"
    static let previewLanguage = "previewLanguage"
    static let deviceUID = "deviceUID"
    static let avoidBluetooth = "avoidBluetooth"
    static let mode = "mode"
    static let rightOption = "rightOption"
    static let useFn = "useFn"
    static let output = "output"
    static let restore = "restore"
    static let sound = "sound"
    static let volume = "volume"
    static let historyDays = "historyDays"
    static let showResult = "showResult"
    static let trimPeriod = "trimPeriod"
    static let appendSpace = "appendSpace"
}

enum OutputMode: String { case paste, clipboard }
enum TriggerMode: String { case automatic, hold, toggle, doubleTap, holdAndDoubleTap }

struct Preferences {
    static let defaultLanguage = "en"
    static let defaultPreviewLanguage = "en_US"

    static var languages: [(String, String)] {
        let interface = AppLanguage.load()
        return ["auto", "en", "es", "ca", "fr", "de", "it", "pt", "eu", "gl", "nl", "pl", "ja", "zh", "ko"]
            .map { ($0, interface.languageName($0)) }
    }

    static func register(_ defaults: UserDefaults = .standard) {
        // Antes de 2.1, los idiomas implícitos no se escribían en las preferencias.
        // Conservamos esos valores al actualizar sin afectar a instalaciones nuevas.
        if defaults.object(forKey: AppLanguage.preference) == nil {
            if defaults.bool(forKey: "introduced") {
                for (key, value) in [(PrefKey.language, "auto"), (PrefKey.localLanguage, "auto"),
                                     (PrefKey.previewLanguage, "es_ES")] where defaults.object(forKey: key) == nil {
                    defaults.set(value, forKey: key)
                }
            }
            defaults.set(AppLanguage.english.rawValue, forKey: AppLanguage.preference)
        }
        defaults.register(defaults: [
            PrefKey.language: defaultLanguage, PrefKey.localLanguage: defaultLanguage,
            PrefKey.preview: true, PrefKey.previewLanguage: defaultPreviewLanguage,
            PrefKey.deviceUID: "", PrefKey.avoidBluetooth: true, PrefKey.mode: TriggerMode.automatic.rawValue,
            PrefKey.useFn: false, PrefKey.output: OutputMode.paste.rawValue, PrefKey.restore: true,
            PrefKey.sound: true, PrefKey.volume: 0.35, PrefKey.historyDays: 0,
            PrefKey.showResult: false, PrefKey.trimPeriod: false, PrefKey.appendSpace: false
        ])
    }

    let language: String
    let previewLanguage: String
    let deviceUID: String
    let avoidBluetooth: Bool
    let output: OutputMode
    let restore: Bool
    let trimPeriod: Bool
    let appendSpace: Bool
    let dictionary: [DictionaryTerm]

    init(_ d: UserDefaults = .standard) {
        language = d.string(forKey: PrefKey.language) ?? Self.defaultLanguage
        previewLanguage = d.string(forKey: PrefKey.previewLanguage) ?? Self.defaultPreviewLanguage
        deviceUID = d.string(forKey: PrefKey.deviceUID) ?? ""
        avoidBluetooth = d.bool(forKey: PrefKey.avoidBluetooth)
        output = OutputMode(rawValue: d.string(forKey: PrefKey.output) ?? "") ?? .paste
        restore = d.bool(forKey: PrefKey.restore)
        trimPeriod = d.bool(forKey: PrefKey.trimPeriod)
        appendSpace = d.bool(forKey: PrefKey.appendSpace)
        dictionary = PersonalDictionary.load(from: d)
    }

    func format(_ text: String) -> String {
        var result = PersonalDictionary.applyReplacements(to: text, terms: dictionary)
        if trimPeriod, result.count > 1, result.hasSuffix("."), !result.hasSuffix("..") {
            result.removeLast()
        }
        if appendSpace, !result.isEmpty { result.append(" ") }
        return result
    }
}
