import Foundation
import ImageIO
import MousecapeCGS

private func withCString(_ s: NSString, _ body: (UnsafeMutablePointer<CChar>) -> Void) {
    var arr = (s as String).utf8CString
    arr.withUnsafeMutableBufferPointer { body($0.baseAddress!) }
}

@_cdecl("UUID")
public func uuidImpl() -> NSString {
    return NSUUID().uuidString as NSString
}

@_cdecl("MMGet")
public func mmGetImpl(_ prompt: NSString) -> NSString {
    Foundation.FileHandle.standardOutput.write((prompt as String).data(using: .utf8)!)
    if let line = readLine() {
        return line as NSString
    }
    return "" as NSString
}

@_cdecl("CGImageWriteToFile")
public func cgImageWriteToFileImpl(_ image: CGImage, _ path: NSString) {
    let url = URL(fileURLWithPath: path as String) as CFURL
    guard let destination = CGImageDestinationCreateWithURL(url, "public.png" as CFString, 1, nil) else {
        mcLog("Failed to write image to \(path)")
        return
    }
    CGImageDestinationAddImage(destination, image, nil)
    if !CGImageDestinationFinalize(destination) {
        mcLog("Failed to write image to \(path)")
    }
}

@_cdecl("tiffDataForImage")
public func tiffDataForImageImpl(_ image: AnyObject) -> NSData? {
    if let bitmap = image as? NSBitmapImageRep {
        return bitmap.tiffRepresentation(using: .lzw, factor: 1.0) as NSData?
    }
    let obj = image as! CGImage
    var mutableData = CFDataCreateMutable(kCFAllocatorDefault, 0)!
    guard let dest = CGImageDestinationCreateWithData(mutableData, "public.png" as CFString, 1, nil) else {
        return nil
    }
    CGImageDestinationAddImage(dest, obj, nil)
    CGImageDestinationFinalize(dest)
    return mutableData as NSData
}

@_cdecl("capeWithIdentifier")
public func capeWithIdentifierImpl(_ identifier: NSString) -> NSDictionary? {
    var frameCount: UInt = 0
    var frameDuration: CGFloat = 0
    var hotSpot = CGPoint.zero
    var size = CGSize.zero
    var representations: Unmanaged<CFArray>?
    var error = CGError(rawValue: 0)

    if !identifier.hasPrefix("com.apple.cursor") {
        var registered = false
        withCString(identifier) { mcIsCursorRegisteredImpl(CGSMainConnectionID(), $0, &registered) }
        if !registered { return nil }
        withCString(identifier) {
            error = CGSCopyRegisteredCursorImages(CGSMainConnectionID(), $0, &size, &hotSpot, &frameCount, &frameDuration, &representations)
        }
    } else {
        let ext = (identifier.pathExtension as NSString).intValue
        error = CoreCursorCopyImages(CGSMainConnectionID(), CGSCursorID(Int32(ext)), &representations, &size, &hotSpot, &frameCount, &frameDuration)
    }

    guard error?.rawValue == 0, let reps = representations?.takeRetainedValue(), CFArrayGetCount(reps) > 0 else {
        return nil
    }

    return [
        MCCursorDictionaryFrameCountKey: NSNumber(value: frameCount),
        MCCursorDictionaryFrameDuratiomKey: NSNumber(value: Double(frameDuration)),
        MCCursorDictionaryHotSpotXKey: NSNumber(value: Double(hotSpot.x)),
        MCCursorDictionaryHotSpotYKey: NSNumber(value: Double(hotSpot.y)),
        MCCursorDictionaryPointsWideKey: NSNumber(value: Double(size.width)),
        MCCursorDictionaryPointsHighKey: NSNumber(value: Double(size.height)),
        MCCursorDictionaryRepresentationsKey: reps as NSArray,
    ] as NSDictionary
}

@_cdecl("cursorMap")
public func cursorMapImpl() -> NSDictionary {
    return [
        "com.apple.cursor.23": "Resize N-S",
        "com.apple.cursor.9": "Camera 2",
        "com.apple.cursor.26": "IBeam H.",
        "com.apple.cursor.29": "Window NE",
        "com.apple.cursor.4": "Busy",
        "com.apple.coregraphics.ArrowCtx": "Ctx Arrow",
        "com.apple.cursor.12": "Open",
        "com.apple.cursor.32": "Window N-S",
        "com.apple.cursor.35": "Window SE",
        "com.apple.cursor.15": "Counting Down",
        "com.apple.cursor.38": "Window W",
        "com.apple.cursor.18": "Resize E",
        "com.apple.cursor.41": "Cell",
        "com.apple.cursor.21": "Resize N",
        "com.apple.cursor.5": "Copy Drag",
        "com.apple.cursor.24": "Ctx Menu",
        "com.apple.cursor.27": "Window E",
        "com.apple.cursor.30": "Window NE-SW",
        "com.apple.cursor.10": "Camera",
        "com.apple.cursor.33": "Window NW",
        "com.apple.cursor.13": "Pointing",
        "com.apple.coregraphics.IBeamXOR": "IBeamXOR",
        "com.apple.coregraphics.Copy": "Copy",
        "com.apple.coregraphics.Arrow": "Arrow",
        "com.apple.cursor.16": "Counting Up/Down",
        "com.apple.cursor.36": "Window S",
        "com.apple.cursor.39": "Resize Square",
        "com.apple.cursor.19": "Resize W-E",
        "com.apple.cursor.42": "Zoom In",
        "com.apple.cursor.22": "Resize S",
        "com.apple.coregraphics.IBeam": "IBeam",
        "com.apple.coregraphics.Move": "Move",
        "com.apple.cursor.7": "Crosshair",
        "com.apple.cursor.25": "Poof",
        "com.apple.coregraphics.Wait": "Wait",
        "com.apple.cursor.2": "Link",
        "com.apple.cursor.28": "Window E-W",
        "com.apple.cursor.31": "Window N",
        "com.apple.cursor.11": "Closed",
        "com.apple.coregraphics.Alias": "Alias",
        "com.apple.coregraphics.Empty": "Empty",
        "com.apple.cursor.14": "Counting Up",
        "com.apple.cursor.34": "Window NW-SE",
        "com.apple.cursor.8": "Crosshair 2",
        "com.apple.cursor.37": "Window SW",
        "com.apple.cursor.17": "Resize W",
        "com.apple.cursor.40": "Help",
        "com.apple.cursor.3": "Forbidden",
        "com.apple.cursor.20": "Cell XOR",
        "com.apple.cursor.43": "Zoom Out",
    ] as NSDictionary
}

@_cdecl("nameForCursorIdentifier")
public func nameForCursorIdentifierImpl(_ identifier: NSString) -> NSString {
    if let name = cursorMapImpl()[identifier] as? NSString {
        return name
    }
    return "Unknown" as NSString
}

private func discoverSynonyms(legacy: [NSString], needle: String, label: String) -> [NSString] {
    mcLog("=== Discovering \(label) Synonyms ===")
    var set = NSMutableOrderedSet()
    for name in legacy {
        set.add(name)
        mcLog("  Added legacy: \(name)")
    }
    mcLog("  Scanning system cursors 0-127...")
    var foundCount = 0
    for cursorID in 0..<128 {
        guard let cname = CGSCursorNameForSystemCursor(CGSCursorID(Int32(cursorID))) else { continue }
        let name = String(cString: cname) as NSString
        if name.length == 0 { continue }
        mcLog("    ID \(String(format: "%3d", cursorID)): \(name)")
        foundCount += 1
        if (name as String).range(of: needle, options: .caseInsensitive) != nil {
            set.add(name)
            mcLog("      ^ Added as \(label) synonym")
        }
    }
    mcLog("  Total system cursors found: \(foundCount)")
    mcLog("  Total \(label) synonyms: \(set.count)")
    return set.array as! [NSString]
}

@_cdecl("MCArrowSynonyms")
public func mcArrowSynonymsImpl() -> [NSString] {
    struct Cache { static let value: [NSString] = discoverSynonyms(legacy: ["com.apple.coregraphics.Arrow" as NSString, "com.apple.coregraphics.ArrowCtx" as NSString], needle: "arrow", label: "Arrow") }
    return Cache.value
}

@_cdecl("MCIBeamSynonyms")
public func mcIBeamSynonymsImpl() -> [NSString] {
    struct Cache { static let value: [NSString] = discoverSynonyms(legacy: ["com.apple.coregraphics.IBeam" as NSString, "com.apple.coregraphics.IBeamXOR" as NSString], needle: "ibeam", label: "IBeam") }
    return Cache.value
}

@_cdecl("MCIsCursorRegistered")
public func mcIsCursorRegisteredImpl(_ cid: CGSConnectionID, _ cursorName: UnsafeMutablePointer<CChar>?, _ registered: UnsafeMutablePointer<Bool>?) -> CGError {
    var size = 0
    let err = CGSGetRegisteredCursorDataSize(cid, cursorName, &size)
    registered?.pointee = err.rawValue == 0 && size > 0
    return err
}

@_cdecl("MCCursorIsPointer")
public func mcCursorIsPointerImpl(_ identifier: NSString) -> Bool {
    struct Cache {
        static let pointers: [NSString] = {
            let c = cursorMapImpl()
            let names = ["Alias", "Arrow", "Busy", "Closed", "Copy Drag", "Counting Down", "Counting Up", "Counting Up/Down", "Ctx Menu", "Forbidden", "Link", "Move", "Open", "Pointing", "Poof", "Wait", "Zoom In", "Zoom Out"]
            var result: [NSString] = []
            for name in names {
                if let keys = c.allKeys(for: name) as? [NSString], let first = keys.first {
                    result.append(first)
                }
            }
            return result
        }()
    }
    return Cache.pointers.contains(identifier)
}

@_cdecl("MCEnumerateAllCursorIdentifiers")
public func mcEnumerateAllCursorIdentifiersImpl(_ block: @escaping @convention(block) (NSString) -> Void) {
    for key in cursorMapImpl().allKeys {
        block(key as! NSString)
    }
    for name in mcArrowSynonymsImpl() {
        block(name)
    }
    for name in mcIBeamSynonymsImpl() {
        block(name)
    }
}

@_cdecl("MCDownsampleSpriteSheetImage")
public func mcDownsampleSpriteSheetImageImpl(_ spriteSheet: CGImage, _ fromCount: UInt, _ toCount: UInt) -> CGImage? {
    let width = spriteSheet.width
    let totalHeight = spriteSheet.height
    let fromInt = Int(fromCount)
    let toInt = Int(toCount)
    let frameHeight = totalHeight / fromInt
    let newTotalHeight = frameHeight * toInt

    guard let space = spriteSheet.colorSpace, let ctx = CGContext(data: nil, width: width, height: newTotalHeight, bitsPerComponent: spriteSheet.bitsPerComponent, bytesPerRow: 0, space: space, bitmapInfo: spriteSheet.bitmapInfo) else {
        return nil
    }

    let step = Double(fromInt - 1) / Double(toInt - 1)
    for i in 0..<toInt {
        var sourceIndex = Int(round(Double(i) * step))
        if sourceIndex > fromInt - 1 { sourceIndex = fromInt - 1 }
        let cropRect = CGRect(x: 0, y: CGFloat(sourceIndex * frameHeight), width: CGFloat(width), height: CGFloat(frameHeight))
        if let frame = spriteSheet.cropping(to: cropRect) {
            let dstRect = CGRect(x: 0, y: CGFloat(i * frameHeight), width: CGFloat(width), height: CGFloat(frameHeight))
            ctx.draw(frame, in: dstRect)
        }
    }

    return ctx.makeImage()
}

@_cdecl("MCWriteBinaryPlist")
public func mcWriteBinaryPlistImpl(_ plist: NSDictionary, _ path: NSString, _ atomically: Bool) -> Bool {
    do {
        let data = try PropertyListSerialization.data(fromPropertyList: plist, format: .binary, options: 0)
        try data.write(to: URL(fileURLWithPath: path as String), options: atomically ? .atomic : [])
        return true
    } catch {
        mcLog("\u{1b}[1m\u{1b}[31mFailed to serialize cape as binary plist\u{1b}[0m")
        return false
    }
}