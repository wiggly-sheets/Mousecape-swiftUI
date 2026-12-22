import Foundation

/// Direct CFPreferences access to the shared com.sdmj76.Mousecape domain.
/// Keys and Darwin notification mirror mousecloak/MCPrefs.m so the helper
/// and the login daemon observe changes made by this app.
enum UserPreferences {
    static let domain = "com.sdmj76.Mousecape"
    static let preferencesChangedNotification = "com.sdmj76.Mousecape.preferencesChanged"

    static let appliedCursorKey = "MCAppliedCursor"
    static let cursorScaleKey = "MCCursorScale"
    static let handednessKey = "MCHandedness"
    static let lightCursorKey = "MCLightCursor"
    static let darkCursorKey = "MCDarkCursor"
    static let appearanceCursorsEnabledKey = "MCAppearanceCursorsEnabled"
    static let launchHelperKey = "launchHelperWithApp"
    static let showMenuBarIconKey = "showMenuBarIcon"
    static let baseCursorKey = "MCBaseCursor"
    static let seededBundledThemesKey = "MCSeededBundledThemes"
    static let cursorShadowKey = "MCCursorShadow"
    static let padCursorCanvasKey = "MCPadCursorCanvas"
    static let helperLoginItemBuildFingerprintKey = "helperLoginItemBuildFingerprint"

    private static let notifiedKeys: Set<String> = [
        appliedCursorKey, lightCursorKey, darkCursorKey, appearanceCursorsEnabledKey,
        cursorShadowKey, padCursorCanvasKey,
    ]

    static func value(forKey key: String) -> Any? {
        CFPreferencesCopyValue(
            key as CFString,
            domain as CFString,
            kCFPreferencesCurrentUser,
            kCFPreferencesAnyHost
        )
    }

    static func string(forKey key: String) -> String? {
        value(forKey: key) as? String
    }

    static func bool(forKey key: String, defaultValue: Bool = false) -> Bool {
        (value(forKey: key) as? Bool) ?? defaultValue
    }

    static func double(forKey key: String) -> Double? {
        (value(forKey: key) as? NSNumber)?.doubleValue
    }

    static func setValue(_ value: Any?, forKey key: String) {
        // nil deletes the key; casting a nil optional to CFPropertyList traps, so map first.
        let plist: CFPropertyList? = value.map { $0 as CFPropertyList }
        CFPreferencesSetValue(
            key as CFString,
            plist,
            domain as CFString,
            kCFPreferencesCurrentUser,
            kCFPreferencesAnyHost
        )
        if notifiedKeys.contains(key) {
            CFNotificationCenterPostNotification(
                CFNotificationCenterGetDarwinNotifyCenter(),
                CFNotificationName(rawValue: preferencesChangedNotification as CFString),
                nil,
                nil,
                true
            )
        }
    }

    // MARK: - Typed accessors

    static var appliedCursor: String? {
        get { string(forKey: appliedCursorKey) }
        set { setValue(newValue, forKey: appliedCursorKey) }
    }

    static var cursorScale: Double? {
        get { double(forKey: cursorScaleKey) }
        set { setValue(newValue.map(NSNumber.init(value:)), forKey: cursorScaleKey) }
    }

    static var handednessLeft: Bool {
        get { bool(forKey: handednessKey) }
        set { setValue(newValue, forKey: handednessKey) }
    }

    static var lightCursor: String? {
        get { string(forKey: lightCursorKey) }
        set { setValue(newValue, forKey: lightCursorKey) }
    }

    static var darkCursor: String? {
        get { string(forKey: darkCursorKey) }
        set { setValue(newValue, forKey: darkCursorKey) }
    }

    static var appearanceCursorsEnabled: Bool {
        get { bool(forKey: appearanceCursorsEnabledKey) }
        set { setValue(newValue, forKey: appearanceCursorsEnabledKey) }
    }

    static var baseCursor: String? {
        get { string(forKey: baseCursorKey) }
        set { setValue(newValue, forKey: baseCursorKey) }
    }

    static var seededBundledThemes: Bool {
        get { bool(forKey: seededBundledThemesKey) }
        set { setValue(newValue, forKey: seededBundledThemesKey) }
    }

    static var launchHelperWithApp: Bool {
        get { bool(forKey: launchHelperKey, defaultValue: true) }
        set { setValue(newValue, forKey: launchHelperKey) }
    }

    static var showMenuBarIcon: Bool {
        get { bool(forKey: showMenuBarIconKey, defaultValue: true) }
        set { setValue(newValue, forKey: showMenuBarIconKey) }
    }

    static var helperLoginItemBuildFingerprint: String? {
        get { string(forKey: helperLoginItemBuildFingerprintKey) }
        set { setValue(newValue, forKey: helperLoginItemBuildFingerprintKey) }
    }

    static var cursorShadow: Bool {
        get { bool(forKey: cursorShadowKey) }
        set { setValue(newValue, forKey: cursorShadowKey) }
    }

    static var padCursorCanvas: Bool? {
        get {
            guard let raw = value(forKey: padCursorCanvasKey) else { return nil }
            return (raw as? Bool) ?? (raw as? NSNumber)?.boolValue
        }
        set { setValue(newValue.map(NSNumber.init(value:)), forKey: padCursorCanvasKey) }
    }
}
