import SwiftUI

struct DictionarySettingsView: View {
    @State private var terms: [DictionaryTerm] = PersonalDictionary.load()

    var body: some View {
        Form {
            Section {
                if terms.isEmpty {
                    Text(localized("No terms yet.")).foregroundStyle(.secondary)
                } else {
                    HStack(spacing: 10) {
                        Text(localized("Preferred spelling")).frame(width: 160, alignment: .leading)
                        Text(localized("Often transcribed as"))
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }
                ForEach($terms) { $term in
                    TermRow(term: $term) {
                        let id = term.id
                        terms.removeAll { $0.id == id }
                    }
                }
                Button {
                    terms.append(DictionaryTerm(term: ""))
                } label: {
                    Label(localized("Add Term"), systemImage: "plus")
                }
                .buttonStyle(.borderless)
            } header: {
                Text(localized("Personal vocabulary"))
            } footer: {
                #if SERMO_CODEX
                Text(localized("Enter the spelling you want and separate variants with commas. Sermo saves your dictionary on this Mac and applies replacements after transcription with either engine."))
                    .font(.caption).foregroundStyle(.secondary)
                #else
                Text("Nombres propios, marcas o jerga que el modelo de voz escribe mal. Las variantes (separadas por comas) se sustituyen nada más transcribir, también en el texto en vivo. Además, todos los términos se le pasan al LLM de corrección para que detecte otras variantes parecidas.")
                    .font(.caption).foregroundStyle(.secondary)
                #endif
            }
        }
        .formStyle(.grouped)
        .onChange(of: terms) {
            PersonalDictionary.save(terms.filter { !$0.term.trimmingCharacters(in: .whitespaces).isEmpty })
        }
    }
}

private struct TermRow: View {
    @Binding var term: DictionaryTerm
    let onDelete: () -> Void

    /// Las variantes se editan como texto libre y se separan por comas al guardar.
    @State private var variantsText = ""

    var body: some View {
        HStack(spacing: 10) {
            TextField(localized("Term"), text: $term.term, prompt: Text("Sermo"))
                .frame(width: 160)
            TextField(localized("Variants"), text: $variantsText, prompt: Text(localized("sermon, sir mo")))
            Button(action: onDelete) {
                Image(systemName: "minus.circle")
            }
            .buttonStyle(.borderless)
            .foregroundStyle(.secondary)
            .help(localized("Remove term"))
        }
        .labelsHidden()
        .onAppear { variantsText = term.variants.joined(separator: ", ") }
        .onChange(of: variantsText) {
            term.variants = variantsText
                .split(separator: ",")
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty }
        }
    }
}
