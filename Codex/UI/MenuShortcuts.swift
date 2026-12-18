import SwiftUI

/// El menú muestra todos los atajos con el mismo indicador de AppKit.
/// Una combinación borrada no debe dejar un indicador vacío.
extension View {
    func shortcutBadge(_ label: String?) -> some View {
        badge(label.map { Text(verbatim: $0) })
    }
}

enum MenuCommand: String, CaseIterable {
    case settings = ","
    case quit = "q"

    var title: String {
        switch self {
        case .settings: localized("Settings…")
        case .quit: localized("Quit Sermo")
        }
    }

    var shortcut: String { "⌘" + rawValue.uppercased() }

    /// AppKit dibuja el equivalente de teclado junto al indicador si ambos
    /// están en la misma fila. Separamos la acción de teclado de la fila visible.
    @MainActor static func attachShortcuts(to menu: NSMenu) {
        for command in allCases {
            guard menu.item(withTitle: command.title)?.badge?.stringValue == command.shortcut,
                  !menu.items.contains(where: {
                $0.keyEquivalent == command.rawValue && $0.keyEquivalentModifierMask == .command
            }) else { continue }
            let key = MenuKeyItem(title: "", action: #selector(MenuKeyItem.invoke), keyEquivalent: command.rawValue)
            key.target = key
            key.keyEquivalentModifierMask = .command
            key.isHidden = true
            key.allowsKeyEquivalentWhenHidden = true
            menu.addItem(key)
        }
    }
}

@MainActor
private final class MenuKeyItem: NSMenuItem {
    @objc func invoke() {
        // SwiftUI puede haber reconstruido las filas desde que se abrió el menú.
        guard let menu, let command = MenuCommand(rawValue: keyEquivalent),
              let row = menu.item(withTitle: command.title), !row.isHidden, row.isEnabled else { return }
        menu.performActionForItem(at: menu.index(of: row))
    }
}
