import AppKit

/// Portapapeles de prueba independiente. No lee ni escribe el portapapeles general.
@main
struct ClipboardCheck {
    @MainActor static func main() async throws {
        let board = NSPasteboard.withUniqueName()
        defer { board.releaseGlobally() }
        let clipboard = TextInserter.Clipboard(board)
        func copy(_ text: String) {
            board.clearContents()
            board.setString(text, forType: .string)
        }
        copy("Texto con formato")
        let rich = Data("Contenido enriquecido".utf8)
        board.setData(rich, forType: .html)
        clipboard.write("Último dictado", temporary: true)
        precondition(board.string(forType: .string) == "Último dictado")
        clipboard.write("Último dictado", temporary: true)
        try await Task.sleep(for: .milliseconds(750))
        precondition(board.string(forType: .string) == "Texto con formato")
        precondition(board.data(forType: .html) == rich)

        clipboard.write("Dictado", temporary: true)
        copy("Nueva copia")
        clipboard.write("Dictado", temporary: true)
        try await Task.sleep(for: .milliseconds(750))
        precondition(board.string(forType: .string) == "Nueva copia")

        clipboard.write("Dictado", temporary: true)
        copy("Copia posterior")
        try await Task.sleep(for: .milliseconds(750))
        precondition(board.string(forType: .string) == "Copia posterior")
        clipboard.write("Dictado", temporary: true)
        clipboard.write("Solo copiar", temporary: false)
        try await Task.sleep(for: .milliseconds(750))
        precondition(board.string(forType: .string) == "Solo copiar")
        print("✓ Doble pegado, restauración del formato, cambios externos y copia permanente")
    }
}
