import AVFoundation
import SwiftUI

@main
struct SermoApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @AppStorage(AppLanguage.preference) private var appLanguage = AppLanguage.english
    @ObservedObject private var state = AppState.shared

    init() { Preferences.register() }

    var body: some Scene {
        MenuBarExtra {
            DictationMenu()
                .environment(\.locale, appLanguage.locale)
                .id(appLanguage)
        } label: {
            if let icon {
                Image(systemName: icon).accessibilityLabel("Sermo")
            } else {
                Image("SermoMenu").renderingMode(.template).accessibilityLabel("Sermo")
            }
        }
        .commands {
            CommandGroup(replacing: .appSettings) {
                Button(MenuCommand.settings.title) { delegate.showSettings() }.keyboardShortcut(",")
            }
        }
    }

    private var icon: String? {
        switch state.phase {
        case .recording: state.isPaused ? "pause.circle.fill" : "waveform.circle.fill"
        case .transcribing, .correcting: "ellipsis.circle"
        case .failed: "exclamationmark.triangle"
        default: nil
        }
    }
}

private struct DictationMenu: View {
    @AppStorage(PrefKey.rightOption) private var rightOption = false
    @ObservedObject private var controller = DictationController.shared
    @ObservedObject private var service = TranscriptionService.shared
    @ObservedObject private var state = AppState.shared

    var body: some View {
        Text("Sermo")
        if state.phase == .recording {
            Button(localized("Finish Dictation")) { controller.finish() }
            Button(state.isPaused ? localized("Resume") : localized("Pause")) { controller.togglePause() }
        } else if !state.phase.isBusy {
            Button(localized("Start Dictation")) { controller.toggleFromMenu() }
                .shortcutBadge(rightOption ? localized("Right ⌥") : controller.dictateShortcut)
                .accessibilityHint(rightOption ? localized("Right Option") : controller.dictateShortcut ?? "")
        } else {
            Text(state.phase == .correcting ? localized("Correcting on this Mac…") : localized("Transcribing with \(service.choice.name)…"))
        }
        if state.phase.isBusy {
            Button(localized("Cancel")) { controller.cancel() }.shortcutBadge("Esc")
        } else {
            if let error = controller.lastError { Text(error.localizedDescription) }
            if controller.canRetry {
                if let source = controller.retainedSource, service.choice.allowsRetry(from: source) {
                    Button(localized("Retry with \(service.choice.name)")) { controller.retry() }
                } else {
                    Text(localized("Choose On This Mac to retry this local dictation."))
                }
                Button(localized("Discard Audio")) { controller.discardRetry() }
            }
            if controller.lastText != nil {
                Divider()
                Button(localized("Copy Last Dictation")) { controller.pasteLast(copyOnly: true) }
                Button(localized("Paste Last Dictation")) { controller.pasteLast() }
                    .shortcutBadge(controller.pasteShortcut)
                Button(localized("Forget Last Dictation")) { controller.forgetLast() }
            }
        }
        Divider()
        Menu(localized("Transcription · \(service.choice.name)")) {
            ForEach(TranscriptionSource.allCases) { source in
                Button {
                    service.changeSource(source)
                } label: {
                    Label(source.title, systemImage: service.choice.source == source ? "checkmark" : source.icon)
                }
                .disabled(source == .local && !SpeechModelOption.allCases.contains(where: { ModelStorage.isDownloaded(.speech($0)) }))
            }
        }.disabled(state.phase.isBusy)
        Button(MenuCommand.settings.title) { AppDelegate.shared?.showSettings() }
            .shortcutBadge(MenuCommand.settings.shortcut)
        Button(MenuCommand.quit.title) { NSApp.terminate(nil) }
            .shortcutBadge(MenuCommand.quit.shortcut)
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    static weak var shared: AppDelegate?
    private var window: NSWindow?
    private var cleanup: Timer?

    func applicationDidFinishLaunching(_ notification: Notification) {
        Self.shared = self
        let args = CommandLine.arguments
        if let action = args.dropFirst().first, ["--transcribe", "--preview", "--local", "--local-correct"].contains(action) {
            NSApp.setActivationPolicy(.prohibited)
            Task { await AudioCheck.run(action: action, path: args.dropFirst(2).first) }
            return
        }
        NSApp.setActivationPolicy(.accessory)
        DockIcon.apply()
        DictationController.shared.start()
        NotificationCenter.default.addObserver(self, selector: #selector(prepareMenu(_:)),
            name: NSMenu.didBeginTrackingNotification, object: nil)
        _ = History.shared
        cleanup = Timer.scheduledTimer(withTimeInterval: 3600, repeats: true) { _ in
            Task { @MainActor in History.shared.prune() }
        }
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(sleep),
            name: NSWorkspace.willSleepNotification, object: nil)
        let defaults = UserDefaults.standard
        if !defaults.bool(forKey: "introduced") || Permissions.microphoneStatus != .authorized
            || TranscriptionService.shared.setupError != nil || args.contains("--settings") {
            defaults.set(true, forKey: "introduced")
            showSettings()
        }
    }

    @objc private func prepareMenu(_ notification: Notification) {
        guard let menu = notification.object as? NSMenu else { return }
        MenuCommand.attachShortcuts(to: menu)
    }

    @objc private func sleep() {
        DictationController.shared.interruptRecording()
    }

    func applicationWillTerminate(_ notification: Notification) {
        DictationController.shared.cancel()
        cleanup?.invalidate()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showSettings()
        return true
    }

    func showSettings() {
        if window == nil {
            let settings = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 845, height: 660),
                styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                backing: .buffered, defer: false)
            settings.title = "Sermo"
            settings.contentViewController = NSHostingController(rootView: SettingsView())
            settings.isReleasedWhenClosed = false
            settings.center()
            settings.setFrameAutosaveName("SermoCodexSettings")
            settings.delegate = self
            window = settings
        }
        NSApp.setActivationPolicy(.regular)
        DockIcon.apply()
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate()
    }

    func windowWillClose(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
    }
}
