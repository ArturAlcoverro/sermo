import Foundation

/// Un término del diccionario personal: cómo debe escribirse y cómo suele transcribirlo mal el modelo de voz.
struct DictionaryTerm: Codable, Identifiable, Hashable {
    var id = UUID()
    var term: String
    var variants: [String] = []
}

/// Diccionario personal. Se usa en dos sitios: las variantes se sustituyen nada más transcribir
/// (también en la vista previa en vivo) y los términos se le pasan al LLM para que pille variantes
/// que no estén apuntadas.
enum PersonalDictionary {
    /// Lee los términos guardados. Si solo existe la lista antigua (una palabra por línea), la convierte.
    static func load(from defaults: UserDefaults = .standard) -> [DictionaryTerm] {
        if let data = defaults.data(forKey: PrefKey.dictionaryTerms),
           let terms = try? JSONDecoder().decode([DictionaryTerm].self, from: data)
        {
            return terms
        }
        return (defaults.string(forKey: PrefKey.dictionary) ?? "")
            .split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
            .map { DictionaryTerm(term: $0) }
    }

    static func save(_ terms: [DictionaryTerm], to defaults: UserDefaults = .standard) {
        defaults.set(try? JSONEncoder().encode(terms), forKey: PrefKey.dictionaryTerms)
    }

    /// Sustituye cada variante por su término. Solo palabras completas y sin distinguir mayúsculas;
    /// los espacios de una variante de varias palabras aceptan cualquier separación.
    static func applyReplacements(to text: String, terms: [DictionaryTerm]) -> String {
        let pairs = terms
            .flatMap { term in term.variants.map { (variant: $0, term: term.term) } }
            .map { (variant: $0.variant.trimmingCharacters(in: .whitespaces), term: $0.term.trimmingCharacters(in: .whitespaces)) }
            .filter { !$0.variant.isEmpty && !$0.term.isEmpty }
            // Las variantes largas primero, para que "de al" gane a "de".
            .sorted { $0.variant.count > $1.variant.count }

        var result = text
        for pair in pairs {
            let words = pair.variant.split(whereSeparator: \.isWhitespace)
                .map { NSRegularExpression.escapedPattern(for: String($0)) }
            let pattern = "(?<![\\p{L}\\p{N}])" + words.joined(separator: "\\s+") + "(?![\\p{L}\\p{N}])"
            guard let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive) else { continue }
            result = regex.stringByReplacingMatches(
                in: result,
                range: NSRange(result.startIndex..., in: result),
                withTemplate: NSRegularExpression.escapedTemplate(for: pair.term))
        }
        return result
    }
}
