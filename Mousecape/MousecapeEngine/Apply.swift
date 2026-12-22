import Foundation
import MousecapeEngineC
import MousecapeCGS

// Helper to check if cursor type should be mirrored in left-hand mode
private func shouldMirrorCursorType(_ identifier: String) -> Bool {
    let noMirrorTypes: Set<String> = [
        "com.apple.cursor.29", // windowNE
        "com.apple.cursor.33", // windowNW
        "com.apple.cursor.35", // windowSE
        "com.apple.cursor.37", // windowSW
        "com.apple.cursor.30", // windowNESW
        "com.apple.cursor.34", // windowNWSE
    ]
    return !noMirrorTypes.contains(identifier)
}

private func mcRegisterImagesForCursorName(frameCount: UInt, frameDuration: CGFloat, hotSpot: CGPoint, size: CGSize, images: [CGImage], name: String) -> Bool {
    let cid = CGSMainConnectionID()
    mcLog("--- Registering cursor ---")
    mcLog("  Name: \(name)")
    mcLog("  CGSConnectionID: \(cid)")
    mcLog("  Size: \(size.width)x\(size.height) points")
    mcLog("  HotSpot: (\(hotSpot.x), \(hotSpot.y))")
    mcLog("  Frames: \(frameCount), Duration: \(frameDuration) sec")
    mcLog("  Images array count: \(images.count)")

    #if DEBUG
    for (i, img) in images.enumerated() {
        mcLog("    Image[\(i)]: \(img.width)x\(img.height) pixels, \(img.bitsPerComponent) bpc, \(img.bitsPerPixel) bpp")
    }
    #endif

    // Validate and clamp hot spot to valid range to prevent CGError=1000
    var hotSpot = hotSpot
    var clamped = false
    if hotSpot.x < 0 {
        hotSpot.x = 0
        clamped = true
    } else if size.width > 0 && hotSpot.x >= size.width {
        hotSpot.x = size.width - 1
        clamped = true
    }
    if hotSpot.y < 0 {
        hotSpot.y = 0
        clamped = true
    } else if size.height > 0 && hotSpot.y >= size.height {
        hotSpot.y = size.height - 1
        clamped = true
    }
    if clamped {
        mcLog("\u{1b}[33m  Hot spot was out of bounds, clamped to (\(hotSpot.x), \(hotSpot.y))\u{1b}[0m")
    }

    mcLog("  Calling CGSRegisterCursorWithImages...")
    var seed: Int32 = 0
    let err = name.withCString { cName in
        CGSRegisterCursorWithImages(cid, UnsafeMutablePointer(mutating: cName), true, true, size, hotSpot, frameCount, frameDuration, images as CFArray, &seed)
    }
    mcLog("  Result: \(err.rawValue == 0 ? "SUCCESS" : "FAILED") (CGError=\(err.rawValue), seed=\(seed))")
    return err.rawValue == 0
}

@_cdecl("applyCursorForIdentifier")
public func applyCursorForIdentifierImpl(_ frameCount: UInt, _ frameDuration: CGFloat, _ hotSpot: CGPoint, _ size: CGSize, _ images: NSArray, _ ident: NSString, _ repeatCount: UInt) -> Bool {
    let identStr = ident as String
    mcLog("=== applyCursorForIdentifier ===")
    mcLog("  Identifier: \(identStr)")
    if frameCount > MCMaxFrameCount || frameCount < 1 {
        mcLog("\u{1b}[1m\u{1b}[31mFrame count of \(identStr) out of range [1...\(MCMaxFrameCount)]")
        return false
    }

    // Special handling for Arrow on newer macOS where the underlying name may have changed.
    let isArrow = identStr == "com.apple.coregraphics.Arrow" || identStr == "com.apple.coregraphics.ArrowCtx"
    let isIBeam = identStr == "com.apple.coregraphics.IBeam" || identStr == "com.apple.coregraphics.IBeamXOR"
    mcLog("  Is Arrow: \(isArrow ? "YES" : "NO"), Is IBeam: \(isIBeam ? "YES" : "NO")")

    let cgImages: [CGImage] = images.map { $0 as! CGImage }

    if isArrow {
        var anySuccess = false
        let synonyms = mcArrowSynonymsImpl()
        mcLog("  Arrow synonyms to register: \(synonyms.count)")
        for syn in synonyms { mcLog("    - \(syn)") }
        for name in synonyms where name.length > 0 {
            if mcRegisterImagesForCursorName(frameCount: frameCount, frameDuration: frameDuration, hotSpot: hotSpot, size: size, images: cgImages, name: name as String) {
                anySuccess = true
            }
        }
        if !synonyms.contains(identStr as NSString) {
            mcLog("  Trying legacy identifier: \(identStr)")
            if mcRegisterImagesForCursorName(frameCount: frameCount, frameDuration: frameDuration, hotSpot: hotSpot, size: size, images: cgImages, name: identStr) {
                anySuccess = true
            }
        }
        CGSSetDockCursorOverride(CGSMainConnectionID(), false)
        mcLog("  Arrow registration result: \(anySuccess ? "SUCCESS" : "FAILED")")
        return anySuccess
    }

    if isIBeam {
        var anySuccess = false
        let synonyms = mcIBeamSynonymsImpl()
        mcLog("  IBeam synonyms to register: \(synonyms.count)")
        for syn in synonyms { mcLog("    - \(syn)") }
        for name in synonyms where name.length > 0 {
            if mcRegisterImagesForCursorName(frameCount: frameCount, frameDuration: frameDuration, hotSpot: hotSpot, size: size, images: cgImages, name: name as String) {
                anySuccess = true
            }
        }
        if !synonyms.contains(identStr as NSString) {
            mcLog("  Trying legacy identifier: \(identStr)")
            if mcRegisterImagesForCursorName(frameCount: frameCount, frameDuration: frameDuration, hotSpot: hotSpot, size: size, images: cgImages, name: identStr) {
                anySuccess = true
            }
        }
        CGSSetDockCursorOverride(CGSMainConnectionID(), false)
        mcLog("  IBeam registration result: \(anySuccess ? "SUCCESS" : "FAILED")")
        return anySuccess
    }

    mcLog("  Using default registration")
    return mcRegisterImagesForCursorName(frameCount: frameCount, frameDuration: frameDuration, hotSpot: hotSpot, size: size, images: cgImages, name: identStr)
}

@_cdecl("applyCapeForIdentifier")
public func applyCapeForIdentifierImpl(_ cursor: NSDictionary, _ identifier: NSString, _ restore: Bool, _ animateOnApply: Bool) -> Bool {
    let identStr = identifier as String
    mcLog("=== applyCapeForIdentifier ===")
    mcLog("  Identifier: \(identStr)")
    mcLog("  Restore mode: \(restore ? "YES" : "NO")")
    mcLog("  Animate on apply: \(animateOnApply ? "YES" : "NO")")

    let lefty = (mcDefaultImpl(MCPreferencesHandednessKey as NSString) as? NSNumber)?.boolValue ?? false
    let pointer = mcCursorIsPointerImpl(identStr as NSString)
    let frameCount = cursor[MCCursorDictionaryFrameCountKey] as? NSNumber
    let frameDuration = cursor[MCCursorDictionaryFrameDuratiomKey] as? NSNumber

    mcLog("  Lefty mode: \(lefty ? "YES" : "NO")")
    mcLog("  Is pointer: \(pointer ? "YES" : "NO")")
    mcLog("  FrameCount: \(String(describing: frameCount))")
    mcLog("  FrameDuration: \(String(describing: frameDuration))")

    var hotSpot = CGPoint(x: (cursor[MCCursorDictionaryHotSpotXKey] as? NSNumber)?.doubleValue ?? 0,
                          y: (cursor[MCCursorDictionaryHotSpotYKey] as? NSNumber)?.doubleValue ?? 0)
    let size = CGSize(width: (cursor[MCCursorDictionaryPointsWideKey] as? NSNumber)?.doubleValue ?? 0,
                      height: (cursor[MCCursorDictionaryPointsHighKey] as? NSNumber)?.doubleValue ?? 0)
    let reps = cursor[MCCursorDictionaryRepresentationsKey] as? NSArray ?? []

    mcLog("  HotSpot: (\(hotSpot.x), \(hotSpot.y))")
    mcLog("  Size: \(size.width)x\(size.height)")
    mcLog("  Representations count: \(reps.count)")

    let shouldMirror = lefty && !restore && shouldMirrorCursorType(identStr)
    if shouldMirror {
        mcLog("Lefty mode for \(identStr)")
        hotSpot.x = size.width - hotSpot.x - 1
    }

    var images: [CGImage] = []
    for object in reps {
        var rep: NSBitmapImageRep
        let isCGImage = object is CGImage
        if isCGImage {
            rep = NSBitmapImageRep(cgImage: object as! CGImage)
        } else {
            rep = NSBitmapImageRep(data: object as! Data)!
        }
        rep = rep.retaggedSRGBSpace()

        if !shouldMirror {
            if isCGImage {
                images.append(object as! CGImage)
                continue
            }
            images.append(rep.cgImage!)
        } else {
            let newRep = NSBitmapImageRep(bitmapDataPlanes: nil,
                                          pixelsWide: rep.pixelsWide,
                                          pixelsHigh: rep.pixelsHigh,
                                          bitsPerSample: 8,
                                          samplesPerPixel: 4,
                                          hasAlpha: true,
                                          isPlanar: false,
                                          colorSpaceName: .deviceRGB,
                                          bytesPerRow: 4 * rep.pixelsWide,
                                          bitsPerPixel: 32)!
            let ctx = NSGraphicsContext(bitmapImageRep: newRep)!
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = ctx
            let transform = NSAffineTransform()
            transform.translateX(by: CGFloat(rep.pixelsWide), yBy: 0)
            transform.scaleX(by: -1, yBy: 1)
            transform.concat()
            rep.draw(in: NSRect(x: 0, y: 0, width: rep.pixelsWide, height: rep.pixelsHigh),
                     from: .zero,
                     operation: .sourceOver,
                     fraction: 1.0,
                     respectFlipped: false,
                     hints: nil)
            NSGraphicsContext.restoreGraphicsState()
            images.append(newRep.cgImage!)
        }
    }

    // Static mode (Animate=NO): register only the first frame so the applied
    // cursor is static. Crop happens after the mirror loop so the first frame
    // is already mirrored. The full sprite sheet stays in the file untouched.
    var applyFrameCount = frameCount?.uintValue ?? 0
    if !animateOnApply && applyFrameCount > 1 {
        mcLog("Static mode: registering first frame only (Animate=NO)")
        var staticImages: [CGImage] = []
        for full in images {
            let frameH = full.height / Int(applyFrameCount)
            if let firstFrame = full.cropping(to: CGRect(x: 0, y: 0, width: full.width, height: frameH)) {
                staticImages.append(firstFrame)
            } else {
                staticImages.append(full)
            }
        }
        images = staticImages
        applyFrameCount = 1
    }

    return applyCursorForIdentifierImpl(applyFrameCount, frameDuration?.doubleValue ?? 0, hotSpot, size, images as NSArray, identifier, 0)
}

// Internal implementation with reapply mode support.
private func applyCapeInternal(_ dictionary: NSDictionary, _ isReapply: Bool) -> Bool {
    let cid = CGSMainConnectionID()
    let hidden = CGSHideCursor(cid).rawValue == 0
    defer { if hidden { CGSShowCursor(cid) } }
    let cursors = dictionary[MCCursorDictionaryCursorsKey] as? NSDictionary ?? [:]
    let name = dictionary[MCCursorDictionaryCapeNameKey] as? String ?? ""
    let version = dictionary[MCCursorDictionaryCapeVersionKey] as? NSNumber
    // Absent key (older cape) → animate (default YES)
    let animateNum = dictionary[MCCapeDictionaryAnimateKey] as? NSNumber
    let animateOnApply = animateNum?.boolValue ?? true

    mcLog("========================================")
    mcLog("=== APPLYING CAPE (\(isReapply ? "REAPPLY" : "FRESH")) ===")
    mcLog("========================================")
    mcLog("Cape name: \(name)")
    mcLog("Cape identifier: \(String(describing: dictionary[MCCursorDictionaryIdentifierKey]))")
    mcLog("Cape version: \(version?.floatValue ?? 0)")
    mcLog("Animate on apply: \(animateOnApply ? "YES" : "NO")")
    mcLog("Total cursors: \(cursors.count)")
    mcLog("Cursor identifiers:")
    for key in cursors.allKeys {
        mcLog("  - \(key)")
    }

    if !isReapply {
        mcLog("--- Calling resetAllCursors ---")
        resetAllCursorsWhileHiddenImpl()
        mcLog("--- Calling backupAllCursors ---")
        if !backupAllCursorsImpl() {
            mcLog("Aborting fresh apply because a cursor could not be backed up")
            return false
        }
    } else {
        mcLog("--- Skipping reset/backup (reapply mode) ---")
    }

    mcLog("--- Applying cursors ---")
    var successCount = 0
    var skippedCount = 0
    var failedCount = 0

    for (key, _) in cursors as! [AnyHashable: Any] {
        let cape = cursors[key] as? NSDictionary ?? [:]
        let keyStr = key as? String ?? "\(key)"
        mcLog("Hooking for \(keyStr)")

        let reps = cape[MCCursorDictionaryRepresentationsKey] as? NSArray
        if reps == nil || reps!.count == 0 {
            mcLog("\u{1b}[33m  Skipping cursor \(keyStr) - no image data (Representations count: 0)\u{1b}[0m")
            skippedCount += 1
            continue
        }

        let success = applyCapeForIdentifierImpl(cape, keyStr as NSString, false, animateOnApply)
        if !success {
            mcLog("\u{1b}[33m  Failed to apply cursor \(keyStr) - continuing with remaining cursors...\u{1b}[0m")
            failedCount += 1
        } else {
            successCount += 1
        }
    }

    mcLog("--- Application Summary ---")
    mcLog("  Total cursors: \(cursors.count)")
    mcLog("  Successfully applied: \(successCount)")
    mcLog("  Skipped (no images): \(skippedCount)")
    mcLog("  Failed: \(failedCount)")

    if successCount == 0 {
        mcLog("\u{1b}[1m\u{1b}[31mNo cursors were successfully applied! \u{1b}[0m")
        return false
    }

    mcSetDefaultForImpl(dictionary[MCCursorDictionaryIdentifierKey] as AnyObject?, MCPreferencesAppliedCursorKey as NSString, NSString(string: kCFPreferencesCurrentUser), NSString(string: kCFPreferencesAnyHost))

    if skippedCount > 0 || failedCount > 0 {
        mcLog("\u{1b}[1m\u{1b}[32mApplied \(name) with warnings (success: \(successCount), skipped: \(skippedCount), failed: \(failedCount))\u{1b}[0m")
    } else {
        mcLog("\u{1b}[1m\u{1b}[32mApplied \(name) successfully! (all \(successCount) cursors)\u{1b}[0m")
    }
    mcLog("========================================")
    return true
}

@_cdecl("applyCape")
public func applyCapeImpl(_ dictionary: NSDictionary) -> Bool {
    applyCapeInternal(dictionary, false)
}

@_cdecl("applyCapeReapply")
public func applyCapeReapplyImpl(_ dictionary: NSDictionary) -> Bool {
    applyCapeInternal(dictionary, true)
}

private func applyCapeAtPathCommon(path: NSString, reapply: Bool) -> Bool {
    let pathStr = path as String
    mcLog("========================================")
    mcLog("=== \(reapply ? "applyCapeAtPathReapply" : "applyCapeAtPath") ===")
    mcLog("========================================")
    mcLog("Input path: \(pathStr)")
    if pathStr.isEmpty {
        mcLog("\u{1b}[1m\u{1b}[31mInvalid path\u{1b}[0m")
        return false
    }
    let realPath = (pathStr as NSString).resolvingSymlinksInPath
    let standardPath = (realPath as NSString).standardizingPath
    mcLog("Real path: \(realPath)")
    mcLog("Standard path: \(standardPath)")
    mcLog("File exists: \(FileManager.default.fileExists(atPath: standardPath) ? "YES" : "NO")")
    mcLog("File readable: \(FileManager.default.isReadableFile(atPath: standardPath) ? "YES" : "NO")")
    if (standardPath as NSString).pathExtension != "cape" {
        mcLog("\u{1b}[1m\u{1b}[31mInvalid file extension - must be .cape\u{1b}[0m")
        return false
    }
    if !FileManager.default.isReadableFile(atPath: standardPath) {
        mcLog("\u{1b}[1m\u{1b}[31mFile not readable at path\u{1b}[0m")
        return false
    }
    mcLog("Loading cape file...")
    if let cape = NSDictionary(contentsOfFile: standardPath) {
        mcLog("Cape file loaded successfully, applying\(reapply ? " in reapply mode" : "")...")
        return applyCapeInternal(cape, reapply)
    }
    mcLog("\u{1b}[1m\u{1b}[31mCould not parse valid cape file\u{1b}[0m")
    return false
}

@_cdecl("applyCapeAtPath")
public func applyCapeAtPathImpl(_ path: NSString) -> Bool {
    applyCapeAtPathCommon(path: path, reapply: false)
}

@_cdecl("applyCapeAtPathReapply")
public func applyCapeAtPathReapplyImpl(_ path: NSString) -> Bool {
    applyCapeAtPathCommon(path: path, reapply: true)
}