import Foundation

enum PrefKey {
    static let dictionaryTerms = "dictionaryTerms"
    static let dictionary = "dictionary"
    static let language = "language"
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
    static let languages = [
        ("auto", "Detección automática"), ("es", "Español"), ("ca", "Catalán"),
        ("en", "Inglés"), ("fr", "Francés"), ("de", "Alemán"), ("it", "Italiano"),
        ("pt", "Portugués"), ("eu", "Euskera"), ("gl", "Gallego"), ("nl", "Neerlandés"),
        ("pl", "Polaco"), ("ja", "Japonés"), ("zh", "Chino"), ("ko", "Coreano")
    ]

    static func register() {
        UserDefaults.standard.register(defaults: [
            PrefKey.language: "auto", PrefKey.preview: true, PrefKey.previewLanguage: "es_ES",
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
        language = d.string(forKey: PrefKey.language) ?? "auto"
        previewLanguage = d.string(forKey: PrefKey.previewLanguage) ?? "es_ES"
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
