import AppKit
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    static private(set) weak var shared: AppDelegate?

    private var settingsWindow: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        AppDelegate.shared = self
        Preferences.registerDefaults()

        if let index = CommandLine.arguments.firstIndex(of: "--transcribe") {
            NSApp.setActivationPolicy(.prohibited)
            let paths = Array(CommandLine.arguments.dropFirst(index + 1))
            Task { await CommandLineTest.run(paths: paths) }
            return
        }

        NSApp.setActivationPolicy(.accessory)
        ModelManager.shared.apply()
        DictationController.shared.start()

        let defaults = UserDefaults.standard
        let needsSetup = Permissions.microphoneStatus != .authorized || !Permissions.isAccessibilityTrusted
        if !defaults.bool(forKey: PrefKey.didShowOnboarding) || needsSetup {
            defaults.set(true, forKey: PrefKey.didShowOnboarding)
            showSettings()
        }
    }

    /// Reabrir la app desde Finder/Spotlight muestra los ajustes.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showSettings()
        return true
    }

    func showSettings() {
        if settingsWindow == nil {
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 820, height: 600),
                styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                backing: .buffered,
                defer: false
            )
            window.title = "Sermo"
            window.contentViewController = NSHostingController(rootView: SettingsView())
            window.isReleasedWhenClosed = false
            window.setFrameAutosaveName("SermoSettings")
            window.delegate = self
            window.center()
            settingsWindow = window
        }
        // Mientras la ventana está abierta, la app aparece en el Dock y en ⌘Tab.
        NSApp.setActivationPolicy(.regular)
        settingsWindow?.makeKeyAndOrderFront(nil)
        NSApp.activate()
    }

    func windowWillClose(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
    }
}
