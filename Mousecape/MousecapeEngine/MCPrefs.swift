import Foundation

// Re-export the remaining C engine module so existing importers of
// MousecapeEngine keep seeing the header declarations (the API contract)
// while implementations migrate to Swift @_cdecl exports.
@_exported import MousecapeEngineC

/// CFPreferences domain, from the kMCDomain macro in MCPrefs.h.
let mcDomain = "com.sdmj76.Mousecape"

@_cdecl("MCDefaultFor")
public func mcDefaultForImpl(_ key: NSString, _ user: NSString, _ host: NSString) -> AnyObject? {
    let value = CFPreferencesCopyValue(key as CFString, mcDomain as CFString, user as CFString, host as CFString)
    #if DEBUG
    mcLog("MCDefaultFor: key=\(key), user=\(user), value=\(value != nil ? "\(value!)" : "(null)")")
    #endif
    return value as AnyObject?
}

@_cdecl("MCDefault")
public func mcDefaultImpl(_ key: NSString) -> AnyObject? {
    let value = CFPreferencesCopyValue(key as CFString, mcDomain as CFString, kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
    #if DEBUG
    mcLog("MCDefault: key=\(key), value=\(value != nil ? "\(value!)" : "(null)")")
    #endif
    return value as AnyObject?
}

@_cdecl("MCSetDefaultFor")
public func mcSetDefaultForImpl(_ value: AnyObject?, _ key: NSString, _ user: NSString, _ host: NSString) {
    #if DEBUG
    mcLog("MCSetDefaultFor: key=\(key), user=\(user), value=\(value != nil ? "\(value!)" : "(null)")")
    #endif
    let oldValue = mcDefaultForImpl(key, user, host)
    CFPreferencesSetValue(key as CFString, value as CFPropertyList?, mcDomain as CFString, user as CFString, host as CFString)
    let changed: Bool
    if let oldObj = oldValue as? NSObject { changed = !oldObj.isEqual(value) }
    else { changed = value != nil }
    if changed && (key.isEqual(MCPreferencesAppliedCursorKey) || key.isEqual(MCPreferencesLightCursorKey)
        || key.isEqual(MCPreferencesDarkCursorKey) || key.isEqual(MCPreferencesAppearanceCursorsEnabledKey)) {
        CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(),
            CFNotificationName("com.sdmj76.Mousecape.preferencesChanged" as CFString), nil, nil, true)
        #if DEBUG
        mcLog("Posted Darwin notification: com.sdmj76.Mousecape.preferencesChanged")
        #endif
    }
}
