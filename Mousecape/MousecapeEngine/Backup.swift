import Foundation
import MousecapeEngineC
import MousecapeCGS

private func withCString(_ s: NSString, _ body: (UnsafeMutablePointer<CChar>) -> Void) {
    var arr = (s as String).utf8CString
    arr.withUnsafeMutableBufferPointer { body($0.baseAddress!) }
}

@_cdecl("backupStringForIdentifier")
public func backupStringForIdentifierImpl(_ identifier: NSString) -> NSString {
    return NSString(format: "com.sdmj76.mousecape.backup.%@", identifier)
}

func backupStringForIdentifier(_ identifier: String) -> String {
    return "com.sdmj76.mousecape.backup.\(identifier)"
}

private func backupRegistered(_ ident: String) -> Bool {
    var registered = false
    withCString(ident as NSString) { _ = mcIsCursorRegisteredImpl(CGSMainConnectionID(), $0, &registered) }
    return registered
}

private func sessionBackupDirectory() -> URL? {
    guard let session = mcLoginSessionIdentifier(), !session.isEmpty, !session.contains("/") else { return nil }
    guard let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return nil }
    return support.appendingPathComponent("Mousecape/Backups", isDirectory: true).appendingPathComponent(session, isDirectory: true)
}

func animationBackupURL(for backupIdent: String) -> URL? {
    guard !backupIdent.contains("/") else { return nil }
    guard let dir = sessionBackupDirectory() else { return nil }
    return dir.appendingPathComponent(backupIdent).appendingPathExtension("plist")
}

func backupExists(_ backupIdent: String) -> Bool {
    if backupRegistered(backupIdent) { return true }
    guard let url = animationBackupURL(for: backupIdent) else { return false }
    return FileManager.default.fileExists(atPath: url.path)
}

func writeAnimationBackup(_ cape: NSDictionary, to url: URL) -> Bool {
    guard let reps = cape[MCCursorDictionaryRepresentationsKey] as? [Any], !reps.isEmpty else {
        mcLog("    Failed to archive backup: no representations")
        return false
    }
    var sheets: [Data] = []
    for object in reps {
        let rep: NSBitmapImageRep
        if CFGetTypeID(object as CFTypeRef) == CGImage.typeID {
            rep = NSBitmapImageRep(cgImage: object as! CGImage)
        } else if let data = object as? Data, let decoded = NSBitmapImageRep(data: data) {
            rep = decoded
        } else {
            mcLog("    Failed to archive backup: invalid representation")
            return false
        }
        guard let png = rep.representation(using: .png, properties: [:]) else {
            mcLog("    Failed to archive backup: PNG encode failed")
            return false
        }
        sheets.append(png)
    }
    let snapshot = cape.mutableCopy() as! NSMutableDictionary
    snapshot[MCCursorDictionaryRepresentationsKey] = sheets
    try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    let ok = mcWriteBinaryPlistImpl(snapshot, url.path as NSString, true)
    if !ok { mcLog("    Failed to archive backup at \(url.path)") }
    return ok
}

func readAnimationBackup(at url: URL) -> NSDictionary? {
    guard let dict = NSDictionary(contentsOf: url) else { return nil }
    guard let reps = dict[MCCursorDictionaryRepresentationsKey] as? [Any], !reps.isEmpty else { return nil }
    guard dict[MCCursorDictionaryFrameCountKey] is NSNumber,
          dict[MCCursorDictionaryFrameDuratiomKey] is NSNumber,
          dict[MCCursorDictionaryPointsWideKey] is NSNumber,
          dict[MCCursorDictionaryPointsHighKey] is NSNumber,
          dict[MCCursorDictionaryHotSpotXKey] is NSNumber,
          dict[MCCursorDictionaryHotSpotYKey] is NSNumber else { return nil }
    let frames = (dict[MCCursorDictionaryFrameCountKey] as? NSNumber)?.uintValue ?? 0
    guard frames >= 1 && frames <= UInt(MCMaxFrameCount) else { return nil }
    var images: [Any] = []
    for object in reps {
        guard let data = object as? Data else { return nil }
        guard let rep = NSBitmapImageRep(data: data), rep.pixelsHigh % Int(frames) == 0, let cg = rep.cgImage else { return nil }
        images.append(cg)
    }
    let mutable = dict.mutableCopy() as! NSMutableDictionary
    mutable[MCCursorDictionaryRepresentationsKey] = images
    return mutable
}

@_cdecl("backupCursorForIdentifier")
public func backupCursorForIdentifierImpl(_ ident: NSString) -> Bool {
    mcLog("  Backing up: \(ident)")

    if !ident.hasPrefix("com.apple.cursor") && !backupRegistered(ident as String) {
        mcLog("    Skipped - cursor not registered")
        return true
    }

    let backupIdent = backupStringForIdentifierImpl(ident) as String
    if backupExists(backupIdent) {
        mcLog("    Skipped - backup already exists")
        return true
    }

    guard let cape = capeWithIdentifierImpl(ident) else {
        mcLog("    Skipped - no cursor data available")
        return true
    }

    let frames = (cape[MCCursorDictionaryFrameCountKey] as? NSNumber)?.uintValue ?? 0
    if frames > UInt(MCMaxFrameCount) {
        mcLog("    Failed - cursor has \(frames) frames, limit is \(MCMaxFrameCount)")
        return false
    }

    var success = false
    if frames <= 24 {
        success = applyCapeForIdentifierImpl(cape, backupIdent as NSString, true, true)
    } else if let status = MCIPCachedRegistrationStatus(), status.hasPrefix("verified-") {
        let size = CGSize(width: (cape[MCCursorDictionaryPointsWideKey] as? NSNumber)?.doubleValue ?? 0,
                          height: (cape[MCCursorDictionaryPointsHighKey] as? NSNumber)?.doubleValue ?? 0)
        let hotspot = CGPoint(x: (cape[MCCursorDictionaryHotSpotXKey] as? NSNumber)?.doubleValue ?? 0,
                              y: (cape[MCCursorDictionaryHotSpotYKey] as? NSNumber)?.doubleValue ?? 0)
        let duration = (cape[MCCursorDictionaryFrameDuratiomKey] as? NSNumber)?.doubleValue ?? 0
        let reps = cape[MCCursorDictionaryRepresentationsKey] as? [Any] ?? []
        let cid = CGSMainConnectionID()
        var seed: Int32 = 0
        let err = backupIdent.withCString { name in
            MCIPCRegister(cid, name, true, true, size, hotspot, frames, CGFloat(duration), reps, &seed)
        }
        if err.rawValue == 0 {
            if let readback = capeWithIdentifierImpl(backupIdent as NSString) {
                let actualFrames = (readback[MCCursorDictionaryFrameCountKey] as? NSNumber)?.uintValue ?? 0
                let actualDuration = (readback[MCCursorDictionaryFrameDuratiomKey] as? NSNumber)?.doubleValue ?? 0
                success = actualFrames == frames && abs(actualDuration - duration) < 1e-6
            }
            if !success {
                withCString(backupIdent as NSString) { _ = CGSRemoveRegisteredCursor(cid, $0, true) }
            }
        } else {
            mcLog("    Native backup registration failed with CGError=\(err.rawValue)")
        }
    }

    if !success, let url = animationBackupURL(for: backupIdent) {
        success = writeAnimationBackup(cape, to: url)
    }

    mcLog("    Backup result: \(success ? "SUCCESS" : "FAILED")")
    return success
}

@_cdecl("backupAllCursors")
public func backupAllCursorsImpl() -> Bool {
    mcLog("=== backupAllCursors ===")
    mcLog("--- Backing up all cursors ---")
    var allSucceeded = true
    mcEnumerateAllCursorIdentifiersImpl { name in
        if !backupCursorForIdentifierImpl(name) { allSucceeded = false }
    }
    mcLog("=== backupAllCursors complete (\(allSucceeded ? "SUCCESS" : "FAILED")) ===")
    return allSucceeded
}
