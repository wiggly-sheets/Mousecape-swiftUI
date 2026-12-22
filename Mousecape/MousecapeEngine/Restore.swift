import Foundation
import MousecapeEngineC
import MousecapeCGS

private func withCString(_ s: NSString, _ body: (UnsafeMutablePointer<CChar>) -> Void) {
    var arr = (s as String).utf8CString
    arr.withUnsafeMutableBufferPointer { body($0.baseAddress!) }
}

@_cdecl("restoreStringForIdentifier")
public func restoreStringForIdentifierImpl(_ identifier: NSString) -> NSString {
    let prefix = "com.sdmj76.mousecape.backup."
    if identifier.hasPrefix(prefix) && identifier.length > prefix.count {
        return identifier.substring(from: prefix.count) as NSString
    }
    return identifier
}

func restoreStringForIdentifier(_ identifier: String) -> String {
    let prefix = "com.sdmj76.mousecape.backup."
    if identifier.hasPrefix(prefix) && identifier.count > prefix.count {
        return String(identifier.dropFirst(prefix.count))
    }
    return identifier
}

// Pristine factory cursor images shipped in the app bundle
// (DefaultMacCape.cape, extracted system defaults). WindowServer
// registrations, core slots, NSCursor presets, and backups can all
// reflect a previously applied custom cape; disk resources cannot.
private func loadPristineCursors() -> NSDictionary? {
    var path = ProcessInfo.processInfo.environment["MOUSECAPE_DEFAULT_CAPE"]
    if path == nil {
        path = Bundle.main.path(forResource: "DefaultMacCape", ofType: "cape")
    }
    if path == nil {
        var dir = (Bundle.main.executablePath ?? "").components(separatedBy: "/")
            .dropLast().joined(separator: "/")
        for _ in 0..<6 {
            if dir.count <= 1 { break }
            dir = (dir as NSString).deletingLastPathComponent
            let candidate = (dir as NSString).appendingPathComponent("Resources/DefaultMacCape.cape")
            if FileManager.default.fileExists(atPath: candidate) {
                path = candidate
                break
            }
        }
    }
    guard let path, let capeDict = NSDictionary(contentsOfFile: path) else { return nil }
    return capeDict["Cursors"] as? NSDictionary
}

private let pristineCursors: NSDictionary? = loadPristineCursors()

@_cdecl("restoreCursorForIdentifier")
public func restoreCursorForIdentifierImpl(_ ident: NSString) {
    mcLog("  Restoring: \(ident)")
    var registered = false
    withCString(ident) { mcIsCursorRegisteredImpl(CGSMainConnectionID(), $0, &registered) }

    let restoreIdent = restoreStringForIdentifierImpl(ident)
    let cape = capeWithIdentifierImpl(ident)

    mcLog("    Restore target: \(restoreIdent), registered: \(registered ? "YES" : "NO"), cape: \(cape != nil ? "YES" : "NO")")

    // 1) Pristine disk images (factory defaults shipped in the bundle)
    //    win over any WindowServer-side state, polluted or not.
    var pristine = pristineCursors?[restoreIdent] as? NSDictionary
    if pristine == nil && restoreIdent.hasSuffix(".ArrowS") {
        pristine = pristineCursors?["com.apple.coregraphics.Arrow"] as? NSDictionary
    }
    if pristine == nil && restoreIdent.hasSuffix(".IBeamS") {
        pristine = pristineCursors?["com.apple.coregraphics.IBeam"] as? NSDictionary
    }

    var done = false
    var restoredCape: NSDictionary?
    var expectedFrameCount: UInt = 0
    if let pristine {
        done = applyCapeForIdentifier(pristine as! [AnyHashable: Any], restoreIdent as String, true, false)
        mcLog("    Pristine restore: \(restoreIdent)")
        if done {
            let originalFrames = (pristine[MCCursorDictionaryFrameCountKey] as? NSNumber)?.uintValue ?? 0
            // Static restore registers only the first frame.
            expectedFrameCount = originalFrames > 1 ? 1 : originalFrames
            restoredCape = pristine
        }
    }
    if !done, let capeDict = cape as? NSDictionary, registered {
        let success = applyCapeForIdentifier(capeDict as! [AnyHashable: Any], restoreIdent as String, true, true)
        mcLog("    Backup restore result: \(success ? "SUCCESS" : "FAILED")")
        done = success
        if done {
            expectedFrameCount = (capeDict[MCCursorDictionaryFrameCountKey] as? NSNumber)?.uintValue ?? 0
            restoredCape = capeDict
        }
    }
    if !done {
        var removeErr = CGError(rawValue: 0)
        withCString(restoreIdent) { removeErr = CGSRemoveRegisteredCursor(CGSMainConnectionID(), $0, true) }
        if removeErr?.rawValue == 0 {
            mcLog("    Removed override (built-in fallback): \(restoreIdent)")
        } else {
            mcLog("    Skipped - no pristine/backup image, remove err \(removeErr?.rawValue ?? -1)")
        }
    }

    // Only delete a backup once the restored registration matches it.
    var verified = false
    if done, let restoredCape, let readback = capeWithIdentifierImpl(restoreIdent) {
        let actualFrames = (readback[MCCursorDictionaryFrameCountKey] as? NSNumber)?.uintValue ?? 0
        let expectedInterval = (restoredCape[MCCursorDictionaryFrameDuratiomKey] as? NSNumber)?.doubleValue ?? 0
        let actualInterval = (readback[MCCursorDictionaryFrameDuratiomKey] as? NSNumber)?.doubleValue ?? 0
        verified = expectedFrameCount == actualFrames && abs(actualInterval - expectedInterval) < 1e-6
        mcLog("    Restore verification | status=\(verified ? "match" : "mismatch") expected_frames=\(expectedFrameCount) actual_frames=\(actualFrames) expected_interval=\(expectedInterval) actual_interval=\(actualInterval)")
    } else if done {
        mcLog("    Restore verification | status=failed (readback unavailable)")
    }

    if verified && registered {
        withCString(ident) { _ = CGSRemoveRegisteredCursor(CGSMainConnectionID(), $0, true) }
        mcLog("    Removed backup cursor")
    } else if !verified && registered {
        mcLog("    Kept backup cursor | reason=unverified-restore")
    }
}

@_cdecl("resetAllCursors")
public func resetAllCursorsImpl() {
    let cid = CGSMainConnectionID()
    let hidden = CGSHideCursor(cid).rawValue == 0
    defer { if hidden { CGSShowCursor(cid) } }
    resetAllCursorsWhileHiddenImpl()
}

func resetAllCursorsWhileHiddenImpl() {
    mcLog("=== resetAllCursors ===")

    var originalScale: Float = 0
    CGSGetCursorScale(CGSMainConnectionID(), &originalScale)
    let originalScalePref = MCDefault(MCPreferencesCursorScaleKey)

    mcSetDefaultForImpl(NSNumber(value: 1.0), MCPreferencesCursorScaleKey as NSString, NSString(string: kCFPreferencesCurrentUser), NSString(string: kCFPreferencesAnyHost))
    CGSSetCursorScale(CGSMainConnectionID(), 1.0)

    CoreCursorUnregisterAll(CGSMainConnectionID())
    // Unconditional: helper must not reapply the old cape after reset.
    mcSetDefaultForImpl(nil, MCPreferencesAppliedCursorKey as NSString, NSString(string: kCFPreferencesCurrentUser), NSString(string: kCFPreferencesAnyHost))

    mcLog("--- Restoring all cursors ---")
    mcEnumerateAllCursorIdentifiersImpl { name in
        restoreCursorForIdentifierImpl(backupStringForIdentifierImpl(name))
    }

    mcLog("--- Restoring core cursors ---")
    let err = CoreCursorUnregisterAll(CGSMainConnectionID())
    mcLog("CoreCursorUnregisterAll result: \(err.rawValue)")

    if err.rawValue == 0 {
        for i in 0..<45 {
            CoreCursorSet(CGSMainConnectionID(), CGSCursorID(i))
        }
        mcSetDefaultForImpl(nil, MCPreferencesAppliedCursorKey as NSString, NSString(string: kCFPreferencesCurrentUser), NSString(string: kCFPreferencesAnyHost))
        mcLog("\u{1b}[1m\u{1b}[32mSuccessfully restored all cursors.\u{1b}[0m")
    } else {
        mcLog("\u{1b}[1m\u{1b}[31mReceived an error while restoring core cursors.\u{1b}[0m")
    }

    CGSSetCursorScale(CGSMainConnectionID(), originalScale)
    mcSetDefaultForImpl(originalScalePref as AnyObject?, MCPreferencesCursorScaleKey as NSString, NSString(string: kCFPreferencesCurrentUser), NSString(string: kCFPreferencesAnyHost))

    mcLog("=== resetAllCursors complete ===")
}