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

@_cdecl("backupCursorForIdentifier")
public func backupCursorForIdentifierImpl(_ ident: NSString) -> Bool {
    mcLog("  Backing up: \(ident)")

    if !ident.hasPrefix("com.apple.cursor") {
        var registered = false
        withCString(ident) { mcIsCursorRegisteredImpl(CGSMainConnectionID(), $0, &registered) }
        if !registered {
            mcLog("    Skipped - cursor not registered")
            return true
        }
    }

    let backupIdent = backupStringForIdentifierImpl(ident)
    var backupRegistered = false
    withCString(backupIdent) { mcIsCursorRegisteredImpl(CGSMainConnectionID(), $0, &backupRegistered) }

    if backupRegistered {
        mcLog("    Skipped - backup already exists")
        return true
    }

    guard var cape = capeWithIdentifierImpl(ident) else {
        mcLog("    Skipped - no cursor data available")
        return true
    }

    // System cursors like Wait (beach ball) may have >24 frames,
    // but CGSRegisterCursorWithImages only accepts up to 24.
    // Downsample the sprite sheet before registering the backup.
    let frameCount = (cape[MCCursorDictionaryFrameCountKey] as? NSNumber)?.uintValue ?? 0
    if frameCount > MCMaxFrameCount {
        mcLog("    Downsampling backup: \(frameCount) frames -> \(MCMaxFrameCount) frames")

        let processed = cape.mutableCopy() as! NSMutableDictionary
        let frameDuration = (cape[MCCursorDictionaryFrameDuratiomKey] as? NSNumber)?.doubleValue ?? 0
        let adjustedDuration = frameDuration * (Double(frameCount) / Double(MCMaxFrameCount))
        processed[MCCursorDictionaryFrameCountKey] = NSNumber(value: MCMaxFrameCount)
        processed[MCCursorDictionaryFrameDuratiomKey] = NSNumber(value: adjustedDuration)

        var newReps: [Any] = []
        if let representations = cape[MCCursorDictionaryRepresentationsKey] as? [Any] {
            for imageObj in representations {
                let spriteSheet = imageObj as! CGImage
                if let downsampled = mcDownsampleSpriteSheetImageImpl(spriteSheet, frameCount, MCMaxFrameCount) {
                    newReps.append(downsampled)
                } else {
                    newReps.append(imageObj)
                }
            }
        }
        processed[MCCursorDictionaryRepresentationsKey] = newReps
        cape = processed
    }

    let success = applyCapeForIdentifier(cape as! [AnyHashable: Any], backupIdent as String, true, true)
    mcLog("    Backup result: \(success ? "SUCCESS" : "FAILED")")
    return success
}

@_cdecl("backupAllCursors")
public func backupAllCursorsImpl() -> Bool {
    mcLog("=== backupAllCursors ===")
    mcLog("--- Backing up all cursors ---")
    var allSucceeded = true
    mcEnumerateAllCursorIdentifiersImpl { name in
        if !backupCursorForIdentifierImpl(name) {
            allSucceeded = false
        }
    }
    mcLog("=== backupAllCursors complete (success: \(allSucceeded ? "YES" : "NO")) ===")
    return allSucceeded
}