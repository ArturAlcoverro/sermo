import AppKit
import ApplicationServices

/// No reactivamos ventanas del usuario al volver de la red. Si el destino cambia, solo copiamos.
struct PasteTarget {
    private let pid: pid_t?
    private let field: AXUIElement?

    @MainActor init() {
        pid = NSWorkspace.shared.frontmostApplication?.processIdentifier
        field = Self.focusedField(pid)
    }

    @MainActor var isCurrent: Bool {
        guard let pid, NSWorkspace.shared.frontmostApplication?.processIdentifier == pid else { return false }
        let current = Self.focusedField(pid)
        if let field {
            guard let current, CFEqual(field, current) else { return false }
        }
        if let current {
            var role: CFTypeRef?
            AXUIElementCopyAttributeValue(current, kAXSubroleAttribute as CFString, &role)
            if role as? String == kAXSecureTextFieldSubrole { return false }
        }
        return true
    }

    private static func focusedField(_ pid: pid_t?) -> AXUIElement? {
        guard let pid, Permissions.isAccessibilityTrusted else { return nil }
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 0.12)
        var field: CFTypeRef?
        guard AXUIElementCopyAttributeValue(app, kAXFocusedUIElementAttribute as CFString, &field) == .success,
              let field, CFGetTypeID(field) == AXUIElementGetTypeID() else { return nil }
        return (field as! AXUIElement)
    }
}
