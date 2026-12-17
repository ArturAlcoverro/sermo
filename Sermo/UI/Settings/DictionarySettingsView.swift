import SwiftUI

struct DictionarySettingsView: View {
    @State private var terms: [DictionaryTerm] = PersonalDictionary.load()

    var body: some View {
        Form {
            Section {
                if terms.isEmpty {
                    Text("Aún no hay términos.").foregroundStyle(.secondary)
                } else {
                    HStack(spacing: 10) {
                        Text("Se escribe").frame(width: 160, alignment: .leading)
                        Text("Se suele transcribir como")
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
                    Label("Añadir término", systemImage: "plus")
                }
                .buttonStyle(.borderless)
            } header: {
                Text("Vocabulario personal")
            } footer: {
                #if SERMO_CODEX
                Text("Escribe el nombre o la frase que quieres obtener y añade las variantes separadas por comas. Sermo las sustituye en el Mac tras la transcripción, con cualquier motor. El diccionario se guarda aquí.")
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
            TextField("Término", text: $term.term, prompt: Text("Sermo"))
                .frame(width: 160)
            TextField("Variantes", text: $variantsText, prompt: Text("sermón, ser mo"))
            Button(action: onDelete) {
                Image(systemName: "minus.circle")
            }
            .buttonStyle(.borderless)
            .foregroundStyle(.secondary)
            .help("Eliminar término")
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
