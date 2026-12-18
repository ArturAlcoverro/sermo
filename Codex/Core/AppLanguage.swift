import Foundation

/// La interfaz es independiente de los idiomas del borrador y de cada motor.
enum AppLanguage: String, CaseIterable, Identifiable {
    case english = "en"
    case spanish = "es"

    static let preference = "appLanguage"
    var id: String { rawValue }
    var name: String { self == .english ? "English" : "Español" }
    var locale: Locale { Locale(identifier: rawValue) }

    static func load(from defaults: UserDefaults = .standard) -> Self {
        Self(rawValue: defaults.string(forKey: preference) ?? "") ?? .english
    }

    /// Elegimos el paquete explícitamente para que la interfaz pueda cambiar
    /// de idioma en caliente incluso si macOS usa un idioma diferente.
    private static let bundles: [Self: Bundle] = {
        var result = [Self: Bundle]()
        for language in allCases {
            if let url = Bundle.main.url(forResource: language.rawValue, withExtension: "lproj") {
                result[language] = Bundle(url: url)
            }
        }
        return result
    }()

    func text(_ key: String.LocalizationValue) -> String {
        String(localized: key, bundle: Self.bundles[self] ?? .main, locale: locale)
    }

    func languageName(_ code: String) -> String {
        if code == "auto" { return text("Auto-detect") }
        let name = locale.localizedString(forLanguageCode: code) ?? code
        return name.prefix(1).uppercased(with: locale) + name.dropFirst()
    }
}

func localized(_ key: String.LocalizationValue) -> String {
    AppLanguage.load().text(key)
}
