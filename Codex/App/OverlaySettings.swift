import Foundation

extension OverlayAppearance {
    private enum Key {
        static let position = "overlayPosition"
        static let enabled = "overlayEnabled"
        static let wave = "overlayWave"
        static let dot = "overlayDot"
        static let controls = "overlayControls"
        static let timer = "overlayTimer"
    }

    /// Reutiliza las preferencias de borrador y resultado de las versiones anteriores.
    static func load(from settings: UserDefaults = .standard) -> Self {
        func enabled(_ name: String) -> Bool { settings.object(forKey: name) as? Bool ?? true }
        return Self(
            position: OverlayPosition(rawValue: settings.string(forKey: Key.position) ?? "") ?? .notch,
            isEnabled: enabled(Key.enabled), showsWave: enabled(Key.wave), showsDot: enabled(Key.dot),
            showsTimer: enabled(Key.timer), showsControls: enabled(Key.controls),
            showsPreview: enabled(PrefKey.preview), showsResult: settings.bool(forKey: PrefKey.showResult)
        )
    }

    func save(to settings: UserDefaults = .standard) {
        settings.set(position.rawValue, forKey: Key.position)
        settings.set(isEnabled, forKey: Key.enabled)
        settings.set(showsWave, forKey: Key.wave)
        settings.set(showsDot, forKey: Key.dot)
        settings.set(showsTimer, forKey: Key.timer)
        settings.set(showsControls, forKey: Key.controls)
        settings.set(showsPreview, forKey: PrefKey.preview)
        settings.set(showsResult, forKey: PrefKey.showResult)
    }
}
