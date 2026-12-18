import AppKit
import SwiftUI

@main
struct MenuCheck {
    @MainActor static func main() {
        _ = NSApplication.shared
        let english = AppLanguage.load() == .english
        precondition(MenuCommand.settings.title == (english ? "Settings…" : "Ajustes…"))
        precondition(MenuCommand.quit.title == (english ? "Quit Sermo" : "Salir de Sermo"))
        var performed: [MenuCommand] = []
        let menu = NSHostingMenu(rootView: Group {
            Button(localized("Start Dictation")) {}.shortcutBadge(localized("Right ⌥"))
            Button(localized("Paste Last Dictation")) {}.shortcutBadge("⌥⌘V")
            Button("Sin atajo") {}.shortcutBadge(nil)
            Button(MenuCommand.settings.title) { performed.append(.settings) }
                .shortcutBadge(MenuCommand.settings.shortcut)
            Button(MenuCommand.quit.title) { performed.append(.quit) }
                .shortcutBadge(MenuCommand.quit.shortcut)
        })
        menu.update()
        MenuCommand.attachShortcuts(to: menu)
        MenuCommand.attachShortcuts(to: menu)
        let visible = menu.items.filter { !$0.isHidden }
        precondition(visible.first?.title == (english ? "Start Dictation" : "Empezar dictado"))
        precondition(visible.map { $0.badge?.stringValue } == [english ? "Right ⌥" : "⌥ derecha", "⌥⌘V", nil, "⌘,", "⌘Q"])
        precondition(visible.allSatisfy { $0.keyEquivalent.isEmpty })
        precondition(menu.items.count == visible.count + 2)
        for (command, code) in [(MenuCommand.settings, UInt16(43)), (.quit, 12)] {
            let event = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: .command,
                                        timestamp: 0, windowNumber: 0, context: nil,
                                        characters: command.rawValue, charactersIgnoringModifiers: command.rawValue,
                                        isARepeat: false, keyCode: code)!
            precondition(menu.performKeyEquivalent(with: event))
        }
        precondition(performed == [.settings, .quit])
        print("✓ \(AppLanguage.load().name) · Un indicador por atajo, sin duplicados. ⌘, y ⌘Q ejecutan su acción una vez.")
    }
}
