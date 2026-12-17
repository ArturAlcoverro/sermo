import AppKit
import Carbon.HIToolbox

/// Coloca el texto en la app que tiene el foco: lo copia al portapapeles y simula ⌘V.
/// Requiere permiso de Accesibilidad; sin él, el texto se queda solo en el portapapeles.
enum TextInserter {
    enum Result {
        case pasted
        case copied
    }

    @MainActor private static let clipboard = Clipboard(.general)

    @MainActor
    static func insert(_ text: String, mode: OutputMode, restoreClipboard: Bool) -> Result {
        let shouldPaste = mode == .paste && Permissions.isAccessibilityTrusted
        clipboard.write(text, temporary: shouldPaste && restoreClipboard)
        guard shouldPaste else { return .copied }
        postCommandV()
        return .pasted
    }

    @MainActor
    final class Clipboard {
        private let board: NSPasteboard
        private var pending: (revision: Int, items: [[NSPasteboard.PasteboardType: Data]])?

        init(_ board: NSPasteboard) { self.board = board }

        func write(_ text: String, temporary: Bool) {
            // Si aún está el dictado anterior, conserva la copia previa al primer pegado.
            // Una nueva copia del usuario siempre tiene prioridad.
            if pending?.revision != board.changeCount { pending = nil }
            let saved = temporary ? (pending?.items ?? snapshot(board)) : nil
            pending = nil
            board.clearContents()
            board.setString(text, forType: .string)
            guard let saved else { return }

            board.setData(Data(), forType: NSPasteboard.PasteboardType("org.nspasteboard.TransientType"))
            let revision = board.changeCount
            pending = (revision, saved)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
                guard let self, let pending = self.pending, pending.revision == revision else { return }
                self.pending = nil
                guard self.board.changeCount == revision else { return }
                restore(pending.items, to: self.board)
            }
        }
    }

    private static func postCommandV() {
        let source = CGEventSource(stateID: .combinedSessionState)
        let keyCode = CGKeyCode(kVK_ANSI_V)
        let down = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: true)
        let up = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: false)
        down?.flags = .maskCommand
        up?.flags = .maskCommand
        down?.post(tap: .cghidEventTap)
        up?.post(tap: .cghidEventTap)
    }

    private static func snapshot(_ pasteboard: NSPasteboard) -> [[NSPasteboard.PasteboardType: Data]] {
        (pasteboard.pasteboardItems ?? []).map { item in
            var entry: [NSPasteboard.PasteboardType: Data] = [:]
            for type in item.types {
                if let data = item.data(forType: type) { entry[type] = data }
            }
            return entry
        }
    }

    private static func restore(_ items: [[NSPasteboard.PasteboardType: Data]], to pasteboard: NSPasteboard) {
        pasteboard.clearContents()
        guard !items.isEmpty else { return }
        let restored = items.map { entry -> NSPasteboardItem in
            let item = NSPasteboardItem()
            for (type, data) in entry { item.setData(data, forType: type) }
            return item
        }
        pasteboard.writeObjects(restored)
    }
}
