import Foundation

/// Reads the macOS Accessibility pointer-colour customisation state.
/// Pointer fill/outline colours override cape artwork in most apps, so a
/// customised pointer can make Mousecape cursors appear only over the Dock.
enum SystemPointerPreferences {
    private static let domain = "com.apple.universalaccess"
    private static let customizedKey = "cursorIsCustomized"

    static var isPointerColorCustomized: Bool {
        let domain = domain as CFString
        CFPreferencesSynchronize(domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
        let value = CFPreferencesCopyValue(
            customizedKey as CFString,
            domain,
            kCFPreferencesCurrentUser,
            kCFPreferencesAnyHost
        )
        return (value as? NSNumber)?.boolValue ?? false
    }

    static let settingsURL = URL(
        string: "x-apple.systempreferences:com.apple.Accessibility-Settings.extension?Display"
    )!
}
