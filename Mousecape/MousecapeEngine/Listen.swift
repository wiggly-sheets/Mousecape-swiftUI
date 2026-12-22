import Foundation
import SystemConfiguration
import MousecapeEngineC
import MousecapeCGS

private func mcStringPref(_ key: String) -> String? {
    let value = mcDefaultImpl(key as NSString)
    return value as? String
}

private func withCString(_ s: NSString, _ body: (UnsafeMutablePointer<CChar>) -> Void) {
    var arr = (s as String).utf8CString
    arr.withUnsafeMutableBufferPointer { body($0.baseAddress!) }
}

func mcLoginSessionIdentifier() -> String? {
    guard let raw = CGSCopyCurrentSessionDictionary() else { return nil }
    let dict = raw.takeRetainedValue() as NSDictionary
    if let uuid = dict["CGSSessionUniqueSessionUUID"] as? String, !uuid.isEmpty {
        return uuid
    }
    if let audit = dict["kCGSSessionAuditIDKey"] as? NSNumber {
        return "audit-\(audit)"
    }
    if let security = dict["kSCSecuritySessionID"] as? NSNumber {
        return "security-\(security)"
    }
    return nil
}

private func mcLoginSessionWasHandled(_ session: String) -> Bool {
    return (mcDefaultImpl(MCPreferencesLastStartupSessionKey as NSString) as? String) == session
}

private func mcMarkLoginSessionHandled(_ session: String) {
    mcSetDefaultForImpl(session as NSString, MCPreferencesLastStartupSessionKey as NSString, NSString(string: kCFPreferencesCurrentUser), NSString(string: kCFPreferencesAnyHost))
    CFPreferencesSynchronize(mcDomain as CFString, kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
}

private func mcSystemBackupExists() -> Bool {
    let backupIdent = backupStringForIdentifierImpl("com.apple.coregraphics.Arrow")
    var registered = false
    withCString(backupIdent) { _ = mcIsCursorRegisteredImpl(CGSMainConnectionID(), $0, &registered) }
    return registered
}

private func mcIsUsableIdentifier(_ ident: String?) -> Bool {
    guard let ident, !ident.isEmpty else { return false }
    return !ident.contains("/") && !ident.contains("..")
}

private func mcCapeFileExists(_ ident: String) -> Bool {
    guard let home = NSHomeDirectoryForUser(NSUserName()) else { return false }
    let capesDir = (home as NSString).appendingPathComponent("Library/Application Support/Mousecape/capes")
    let path = ((capesDir as NSString).appendingPathComponent(ident) as NSString).appendingPathExtension("cape") ?? ""
    return FileManager.default.fileExists(atPath: path)
}

// Returns the cape identifier that should be applied right now.
// When per-appearance cursors are enabled, the identifier configured for the
// current system appearance (light/dark) wins; otherwise (or when that slot
// is empty) the regular applied cursor is used.
private func mcPreferredAppliedIdentifier() -> String? {
    var ident = mcStringPref(MCPreferencesAppliedCursorKey)
    if !mcIsUsableIdentifier(ident) { ident = nil }
    if let flag = mcDefaultImpl(MCPreferencesAppearanceCursorsEnabledKey as NSString) as? NSNumber, flag.boolValue {
        let style = CFPreferencesCopyValue("AppleInterfaceStyle" as CFString, kCFPreferencesAnyApplication, kCFPreferencesCurrentUser, kCFPreferencesAnyHost) as? String
        let slotKey = style == "Dark" ? MCPreferencesDarkCursorKey : MCPreferencesLightCursorKey
        let slot = mcStringPref(slotKey)
        if let slot, mcIsUsableIdentifier(slot), mcCapeFileExists(slot) {
            ident = slot
        } else {
            let base = mcStringPref(MCPreferencesBaseCursorKey)
            if let base, mcIsUsableIdentifier(base), mcCapeFileExists(base) { ident = base }
        }
    }
    return ident
}

private var lastReappliedPath: String?

private func reapplyCurrentUserCape() {
    let capePath = appliedCapePathForUserImpl(NSUserName() as NSString)
    mcLog("Appearance/preferences changed; cape path: \(capePath ?? "(none)")")
    if let capePath, capePath != lastReappliedPath {
        // Guard against our own apply writing MCAppliedCursor and re-posting
        // the Darwin notification back into this observer.
        lastReappliedPath = capePath
        let success = applyCapeAtPathReapplyImpl(capePath as NSString)
        mcLog("Reapply result: \(success ? "SUCCESS" : "FAILED")")
    } else if capePath == nil {
        lastReappliedPath = nil
    }
    setCursorScaleImpl(defaultCursorScaleImpl())
}


private var observersInstalled = false

private func observeAppearanceAndPreferences() {
    if observersInstalled { return }
    observersInstalled = true
    // Reapply when the user switches between light and dark appearance.
    DistributedNotificationCenter.default().addObserver(forName: NSNotification.Name("AppleInterfaceThemeChangedNotification"), object: nil, queue: .main) { _ in
        reapplyCurrentUserCape()
    }
    // Reapply when the light/dark cursor preferences change.
    CFNotificationCenterAddObserver(CFNotificationCenterGetDarwinNotifyCenter(), nil, { _, _, _, _, _ in reapplyCurrentUserCape() } as CFNotificationCallback, "com.sdmj76.Mousecape.preferencesChanged" as CFString, nil, .deliverImmediately)
}

@_cdecl("appliedCapePathForUser")
public func appliedCapePathForUserImpl(_ user: NSString) -> String? {
    let userStr = user as String
    // Validate user - must not be empty or contain path separators
    if userStr.isEmpty || userStr.contains("/") || userStr.contains("..") {
        mcLog("\u{1b}[1m\u{1b}[31mInvalid username\u{1b}[0m")
        return nil
    }

    guard let home = NSHomeDirectoryForUser(userStr) else {
        mcLog("\u{1b}[1m\u{1b}[31mCould not get home directory for user\u{1b}[0m")
        return nil
    }

    let ident = mcPreferredAppliedIdentifier()

    // Validate identifier - remove any path traversal attempts
    if let ident, ident.contains("/") || ident.contains("..") {
        mcLog("\u{1b}[1m\u{1b}[31mInvalid cape identifier\u{1b}[0m")
        return nil
    }

    guard let ident, !ident.isEmpty else { return nil }

    let appSupport = (home as NSString).appendingPathComponent("Library/Application Support")
    var capePath = ((appSupport as NSString).appendingPathComponent("Mousecape/capes") as NSString).appendingPathComponent(ident)
    capePath = (capePath as NSString).appendingPathExtension("cape") ?? capePath

    // Ensure the final path is within the expected directory
    let standardPath = (capePath as NSString).standardizingPath
    let expectedPrefix = (((appSupport as NSString).appendingPathComponent("Mousecape/capes")) as NSString).standardizingPath
    if !standardPath.hasPrefix(expectedPrefix) {
        mcLog("\u{1b}[1m\u{1b}[31mPath traversal detected\u{1b}[0m")
        return nil
    }

    return capePath
}

@discardableResult
private func reapplySavedCape(trigger: String, user: String) -> Bool {
    let capePath = appliedCapePathForUserImpl(user as NSString)
    let session = mcLoginSessionIdentifier()
    let isStartup = trigger == "helper-startup"
    let freshApply = isStartup && session != nil && !(session.map { mcLoginSessionWasHandled($0) } ?? false)
    let sessionLabel = session ?? "(none)"

    guard let capePath else {
        if freshApply, let session { mcMarkLoginSessionHandled(session) }
        mcLog("Apply (\(trigger)): no cape configured")
        return false
    }

    lastReappliedPath = capePath
    let success: Bool
    if freshApply {
        mcLog("Fresh apply (\(trigger), session: \(sessionLabel))")
        success = applyCapeAtPathImpl(capePath as NSString)
    } else {
        mcLog("Reapply (\(trigger), session: \(sessionLabel))")
        success = applyCapeAtPathReapplyImpl(capePath as NSString)
    }
    mcLog("Apply result: \(success ? "SUCCESS" : "FAILED")")

    if freshApply, let session {
        let backupExists = mcSystemBackupExists()
        if success && backupExists {
            mcMarkLoginSessionHandled(session)
        } else {
            mcLog("Login session not marked handled (success: \(success ? "YES" : "NO"), backup: \(backupExists ? "YES" : "NO"))")
        }
    }
    return success
}

@discardableResult
private func reapplyForConsoleUserChange(_ user: String) -> Bool {
    let session = mcLoginSessionIdentifier()
    let stored = mcDefaultImpl(MCPreferencesLastStartupSessionKey as NSString) as? String
    if appliedCapePathForUserImpl(user as NSString) != nil, let session, stored != session {
        if !mcSystemBackupExists() {
            let backupSuccess = backupAllCursorsImpl()
            mcLog("Console user change: backupAllCursors \(backupSuccess ? "SUCCESS" : "FAILED")")
        }
        if mcSystemBackupExists() {
            mcMarkLoginSessionHandled(session)
        } else {
            mcLog("Console user change: no system backup; leaving login session unhandled")
        }
    }
    return reapplySavedCape(trigger: "console-user-change", user: user)
}

@_cdecl("UserSpaceChanged")
public func userSpaceChanged(store: SCDynamicStore?, changedKeys: CFArray?, info: UnsafeMutableRawPointer?) {
    mcLog("========================================")
    mcLog("=== USER SPACE CHANGED EVENT ===")
    mcLog("========================================")

    let currentConsoleUser = SCDynamicStoreCopyConsoleUser(store, nil, nil) as? String

    mcLog("Console user: \(currentConsoleUser ?? "(null)")")
    mcLog("Changed keys count: \(changedKeys != nil ? CFArrayGetCount(changedKeys!) : 0)")

    if currentConsoleUser == nil || currentConsoleUser == "loginwindow" {
        mcLog("Skipping - loginwindow or no user")
        return
    }

    let appliedPath = appliedCapePathForUserImpl(currentConsoleUser! as NSString)
    mcLog("\u{1b}[1m\u{1b}[32mUser Space Changed to \(currentConsoleUser!), applying cape...\u{1b}[0m")
    mcLog("Cape path: \(appliedPath ?? "(none)")")

    if appliedPath != nil {
        let success = reapplyForConsoleUserChange(currentConsoleUser!)
        if !success {
            mcLog("\u{1b}[1m\u{1b}[31mApplication of cape failed\u{1b}[0m")
        }
    } else {
        mcLog("No cape configured for user")
    }

    setCursorScaleImpl(defaultCursorScaleImpl())
    mcLog("Cursor scale applied")
}

@_cdecl("reconfigurationCallback")
public func reconfigurationCallback(display: CGDirectDisplayID, flags: CGDisplayChangeSummaryFlags, userInfo: UnsafeMutableRawPointer?) {
    mcLog("========================================")
    mcLog("=== DISPLAY RECONFIGURATION EVENT ===")
    mcLog("========================================")
    mcLog("Display ID: \(display)")
    mcLog("Flags: 0x\(String(flags.rawValue, radix: 16))")
    mcLog("  kCGDisplayBeginConfigurationFlag: \(flags.contains(.beginConfigurationFlag) ? "YES" : "NO")")
    mcLog("  kCGDisplaySetMainFlag: \(flags.contains(.setMainFlag) ? "YES" : "NO")")
    mcLog("  kCGDisplayAddFlag: \(flags.contains(.addFlag) ? "YES" : "NO")")
    mcLog("  kCGDisplayRemoveFlag: \(flags.contains(.removeFlag) ? "YES" : "NO")")

    let capePath = appliedCapePathForUserImpl(NSUserName() as NSString)
    mcLog("Cape path: \(capePath ?? "(none)")")
    if let capePath {
        let success = applyCapeAtPathReapplyImpl(capePath as NSString)
        mcLog("Apply result: \(success ? "SUCCESS" : "FAILED")")
    }

    // Re-apply the saved cursor scale from preferences.
    // On macOS 27 beta, display reconfiguration can reset the system cursor
    // scale to 1.0, so we must restore from the user's saved preference rather
    // than reading the (already-reset) current value from the system.
    let savedScale = defaultCursorScaleImpl()
    var currentScale: Float = 0
    CGSGetCursorScale(CGSMainConnectionID(), &currentScale)
    mcLog("Cursor scale after display change: \(String(format: "%.2f", currentScale)) (saved: \(String(format: "%.2f", savedScale)))")
    // Force a re-apply even if values match — some macOS versions ignore
    // a "same-value" set and need a nudge to actually take effect.
    CGSSetCursorScale(CGSMainConnectionID(), savedScale + 0.3)
    setCursorScaleImpl(savedScale)
    mcLog("Cursor scale restored to \(String(format: "%.2f", savedScale))")
}

private func makeSessionStore() -> SCDynamicStore {
    let store = SCDynamicStoreCreate(nil, "com.apple.dts.ConsoleUser" as CFString, userSpaceChanged, nil)!
    let key = SCDynamicStoreKeyCreateConsoleUser(nil)
    let keys = [key] as CFArray
    let success = SCDynamicStoreSetNotificationKeys(store, keys, nil)
    precondition(success, "SCDynamicStoreSetNotificationKeys failed")
    return store
}

@_cdecl("listener")
public func listenerImpl() {
    #if DEBUG
    mcLoggerInitImpl()
    #endif

    mcLog("========================================")
    mcLog("=== MOUSECAPE HELPER DAEMON STARTED ===")
    mcLog("========================================")

    let ver = ProcessInfo.processInfo.operatingSystemVersion
    mcLog("macOS version: \(ver.majorVersion).\(ver.minorVersion).\(ver.patchVersion)")
    mcLog("Process: \(ProcessInfo.processInfo.processName) (PID: \(ProcessInfo.processInfo.processIdentifier))")
    mcLog("User: \(NSUserName())")
    mcLog("Home: \(NSHomeDirectory())")

    // Log environment variables
    mcLog("--- Environment Variables ---")
    let env = ProcessInfo.processInfo.environment
    for key in ["USER", "HOME", "DISPLAY", "XPC_SERVICE_NAME"] {
        mcLog("  \(key) = \(env[key] ?? "(null)")")
    }

    let store = makeSessionStore()

    _ = NSApplication.shared
    observeAppearanceAndPreferences()
    CGDisplayRegisterReconfigurationCallback(reconfigurationCallback, nil)
    mcLog("\u{1b}[1m\u{1b}[36mListening for Display changes\u{1b}[0m")

    let rls = SCDynamicStoreCreateRunLoopSource(nil, store, 0)!
    mcLog("\u{1b}[1m\u{1b}[36mListening for User changes\u{1b}[0m")

    // Check CGS Connection
    mcLog("--- Checking CGS Connection ---")
    mcLog("CGSMainConnectionID: \(CGSMainConnectionID())")

    // Apply the cape for the user on load (if configured)
    mcLog("--- Initial Cape Check ---")
    let initialCapePath = appliedCapePathForUserImpl(NSUserName() as NSString)
    mcLog("Cape path: \(initialCapePath ?? "(none)")")
    if let initialCapePath {
        mcLog("--- Applying initial cape ---")
        let applySuccess = applyCapeAtPathImpl(initialCapePath as NSString)
        mcLog("Initial apply result: \(applySuccess ? "SUCCESS" : "FAILED")")
    } else {
        mcLog("No cape configured - running in standby mode")
    }
    setCursorScaleImpl(defaultCursorScaleImpl())
    mcLog("Initial cursor scale applied")

    CFRunLoopAddSource(CFRunLoopGetCurrent(), rls, .defaultMode)
    mcLog("Entering run loop...")
    CFRunLoopRun()

    // Cleanup
    mcLog("Exiting run loop, cleaning up...")
    CFRunLoopSourceInvalidate(rls)

    #if DEBUG
    mcLoggerCloseImpl()
    #endif
}

@_cdecl("startSessionMonitor")
public func startSessionMonitorImpl() {
    enum State { static var started = false }
    if State.started { return }
    State.started = true
    mcLog("========================================")
    mcLog("=== SESSION MONITOR STARTED (in-app) ===")
    mcLog("========================================")

    let store = makeSessionStore()

    observeAppearanceAndPreferences()
    CGDisplayRegisterReconfigurationCallback(reconfigurationCallback, nil)
    mcLog("\u{1b}[1m\u{1b}[36mListening for Display changes\u{1b}[0m")

    let rls = SCDynamicStoreCreateRunLoopSource(nil, store, 0)!
    mcLog("\u{1b}[1m\u{1b}[36mListening for User changes\u{1b}[0m")

    // Apply the cape for the user on load (if configured). First helper start
    // of a login session does a fresh apply to rebuild backups; restarts reapply.
    let initialCapePath = appliedCapePathForUserImpl(NSUserName() as NSString)
    if initialCapePath != nil {
        let applySuccess = reapplySavedCape(trigger: "helper-startup", user: NSUserName())
        mcLog("Initial apply result: \(applySuccess ? "SUCCESS" : "FAILED")")
    } else {
        mcLog("No cape configured - running in standby mode")
    }
    setCursorScaleImpl(defaultCursorScaleImpl())
    mcLog("Initial cursor scale applied")

    CFRunLoopAddSource(CFRunLoopGetMain(), rls, .defaultMode)
    mcLog("Session monitor attached to main run loop (non-blocking)")

    // Intentionally not releasing store/rls — they must stay alive
    // for the lifetime of the app to keep the session monitor active.
    _ = store
    _ = rls
}
