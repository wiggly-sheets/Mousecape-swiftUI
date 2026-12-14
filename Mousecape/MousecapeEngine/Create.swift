import Foundation
import AppKit
import MousecapeEngineC
import MousecapeCGS

// scanf("%lf") emulation: print prompt, read a line, parse Double.
private func promptDouble(_ prompt: String, _ range: ClosedRange<Double>) -> Double? {
    print(prompt, terminator: "")
    guard let line = readLine() else { return nil }
    guard let value = Double(line.trimmingCharacters(in: .whitespaces)) else { return nil }
    return range.contains(value) ? value : nil
}

private func promptUInt(_ prompt: String, _ range: ClosedRange<UInt>) -> UInt? {
    print(prompt, terminator: "")
    guard let line = readLine() else { return nil }
    guard let value = UInt(line.trimmingCharacters(in: .whitespaces)) else { return nil }
    return range.contains(value) ? value : nil
}

@_cdecl("createCape")
public func createCapeImpl(_ input: NSString, _ output: NSString, _ convert: Bool) -> NSError? {
    let cape: NSDictionary?
    if convert {
        let mm = NSDictionary(contentsOfFile: input as String)
        cape = mm.flatMap { createCapeFromMightyMouseImpl($0, nil) }
    } else {
        cape = createCapeFromDirectoryImpl(input)
    }

    func makeError(_ code: Int, _ failureReason: String) -> NSError {
        NSError(domain: MCErrorDomain, code: code, userInfo: [
            NSLocalizedDescriptionKey: NSLocalizedString("Failed to create cape file", comment: ""),
            NSLocalizedFailureReasonErrorKey: failureReason,
        ])
    }

    guard let cape else {
        if convert {
            return makeError(-1, NSLocalizedString("Unable to create a cape from the file specified.", comment: ""))
        } else {
            return makeError(-1, NSLocalizedString("Unable to create a cape from the directory specified.", comment: ""))
        }
    }

    if !cape.write(to: URL(fileURLWithPath: output as String), atomically: false) {
        let reason = String(format: NSLocalizedString("The destination, %@, is not writable.", comment: ""), output as String)
        return makeError(-2, reason)
    }

    return nil
}

@_cdecl("createCapeFromDirectory")
public func createCapeFromDirectoryImpl(_ path: NSString) -> NSDictionary? {
    let manager = FileManager.default
    let pathStr = path as String

    var isDir: ObjCBool = false
    guard manager.fileExists(atPath: pathStr, isDirectory: &isDir), isDir.boolValue else {
        return nil
    }

    let contents = (try? manager.contentsOfDirectory(atPath: pathStr)) ?? []

    let dictionary = NSMutableDictionary()
    dictionary[MCCursorDictionaryVersionKey] = NSNumber(value: MCCursorCreatorVersion)
    dictionary[MCCursorDictionaryMinimumVersionKey] = NSNumber(value: MCCursorParserVersion)

    mcLog("\u{1b}[1mEnter metadata for cape:\u{1b}[0m")
    let author = mmGetImpl("Author" as NSString) as String
    let identifier = mmGetImpl("Identifier" as NSString) as String
    let name = mmGetImpl("Cape Name" as NSString) as String
    mcLog("Cape Version: ")
    guard let version = promptDouble("", 0...1000) else {
        mcLog("\u{1b}[1m\u{1b}[31mInvalid version number\u{1b}[0m")
        return nil
    }
    let hidpi = mmGetImpl("HiDPI? (y/n)" as NSString) as String

    mcLog("")

    let hiDPI = hidpi == "y"

    dictionary[MCCursorDictionaryAuthorKey] = author
    dictionary[MCCursorDictionaryIdentifierKey] = identifier
    dictionary[MCCursorDictionaryCapeNameKey] = name
    dictionary[MCCursorDictionaryCapeVersionKey] = NSNumber(value: version)
    dictionary[MCCursorDictionaryCloudKey] = NSNumber(value: false)
    dictionary[MCCursorDictionaryHiDPIKey] = NSNumber(value: hiDPI)

    let cursors = NSMutableDictionary()

    for subpath in contents {
        let fullPath = (pathStr as NSString).appendingPathComponent(subpath)

        var subIsDir: ObjCBool = false
        _ = manager.fileExists(atPath: fullPath, isDirectory: &subIsDir)
        if !subIsDir.boolValue {
            continue
        }

        let ident = subpath
        let data = NSMutableDictionary()

        print("\u{1b}[1mNeed metadata for \(ident).\u{1b}[0m", terminator: "")
        guard let hotX = promptDouble("X Hotspot: ", 0...1024) else {
            mcLog("\u{1b}[1m\u{1b}[31mInvalid X Hotspot (0-1024)\u{1b}[0m")
            continue
        }
        guard let hotY = promptDouble("Y Hotspot: ", 0...1024) else {
            mcLog("\u{1b}[1m\u{1b}[31mInvalid Y Hotspot (0-1024)\u{1b}[0m")
            continue
        }
        guard let pW = promptDouble("Points Wide: ", 0...1024), pW > 0 else {
            mcLog("\u{1b}[1m\u{1b}[31mInvalid Points Wide (1-1024)\u{1b}[0m")
            continue
        }
        guard let pH = promptDouble("Points High: ", 0...1024), pH > 0 else {
            mcLog("\u{1b}[1m\u{1b}[31mInvalid Points High (1-1024)\u{1b}[0m")
            continue
        }
        guard let fC = promptUInt("Frame Count: ", 1...24) else {
            mcLog("\u{1b}[1m\u{1b}[31mInvalid Frame Count (1-24)\u{1b}[0m")
            continue
        }
        guard let fD = promptDouble("Frame Duration: ", 0...60) else {
            mcLog("\u{1b}[1m\u{1b}[31mInvalid Frame Duration (0-60)\u{1b}[0m")
            continue
        }

        let representations = NSMutableArray()
        let repNames = (try? manager.contentsOfDirectory(atPath: fullPath)) ?? []
        for rep in repNames {
            let repPath = (fullPath as NSString).appendingPathComponent(rep)

            var repIsDir: ObjCBool = false
            _ = manager.fileExists(atPath: repPath, isDirectory: &repIsDir)
            if repIsDir.boolValue || rep == ".DS_Store" {
                continue
            }

            if let data = try? Data(contentsOf: URL(fileURLWithPath: repPath)), let image = NSBitmapImageRep(data: data) {
                if let pngData = image.ensuredSRGBSpace().tiffRepresentation(using: .lzw, factor: 1.0) {
                    representations.add(pngData)
                }
            }
        }

        data[MCCursorDictionaryHotSpotXKey] = NSNumber(value: hotX)
        data[MCCursorDictionaryHotSpotYKey] = NSNumber(value: hotY)
        data[MCCursorDictionaryPointsWideKey] = NSNumber(value: pW)
        data[MCCursorDictionaryPointsHighKey] = NSNumber(value: pH)
        data[MCCursorDictionaryFrameCountKey] = NSNumber(value: fC)
        data[MCCursorDictionaryFrameDuratiomKey] = NSNumber(value: fD)

        data[MCCursorDictionaryRepresentationsKey] = representations
        // NOTE: parity with the ObjC original — keyed by the metadata
        // identifier, not the subpath name.
        cursors[identifier] = data
    }

    if cursors.count == 0 {
        return nil
    }

    dictionary[MCCursorDictionaryCursorsKey] = cursors

    return dictionary
}

@_cdecl("createCapeFromMightyMouse")
public func createCapeFromMightyMouseImpl(_ mightyMouse: NSDictionary, _ metadata: NSDictionary?) -> NSDictionary? {
    let cursors = mightyMouse["Cursors"] as? NSDictionary
    let global = cursors?["Global"] as? NSDictionary
    let cursorData = cursors?["Cursor Data"] as? NSDictionary
    let identifiers = global?["Identifiers"] as? NSDictionary

    guard let cursors, let global, let identifiers, let cursorData else {
        mcLog("\u{1b}[1m\u{1b}[31mMighty Mouse format either invalid or unrecognized.\u{1b}[0m")
        return nil
    }

    let convertedCursors = NSMutableDictionary()

    for (key, _) in identifiers as! [AnyHashable: Any] {
        let keyStr = key as? String ?? "\(key)"
        mcLog("Converting cursor: \(keyStr)")

        let currentCursor = NSMutableDictionary()

        let info = identifiers[key] as? NSDictionary ?? [:]
        let customKey = info["Custom Key"] as? String ?? ""

        let data = cursorData[customKey] as? NSDictionary ?? [:]

        let bpp = data["BitsPerPixel"] as? NSNumber
        let bps = data["BitsPerSample"] as? NSNumber
        let bpr = data["BytesPerRow"] as? NSNumber
        let rawData = data["CursorData"] as? Data
        let spp = data["SamplesPerPixel"] as? NSNumber

        let fc = data["FrameCount"] as? NSNumber
        let fd = data["FrameDuration"] as? NSNumber
        let hotX = data["HotspotX"] as? NSNumber
        let hotY = data["HotspotY"] as? NSNumber
        let wide = data["PixelsWide"] as? NSNumber
        let high = data["PixelsHigh"] as? NSNumber

        guard var rawData, let bps, let spp, let bpr, let bpp, let wide, let high, let fc else {
            continue
        }

        let rep: NSBitmapImageRep? = rawData.withUnsafeMutableBytes { (rawBuffer: UnsafeMutableRawBufferPointer) -> NSBitmapImageRep? in
            guard let base = rawBuffer.baseAddress?.assumingMemoryBound(to: UInt8.self) else { return nil }
            var planePtr: UnsafeMutablePointer<UInt8>? = base
            return NSBitmapImageRep(bitmapDataPlanes: &planePtr,
                                    pixelsWide: wide.intValue,
                                    pixelsHigh: high.intValue * fc.intValue,
                                    bitsPerSample: bps.intValue,
                                    samplesPerPixel: spp.intValue,
                                    hasAlpha: true,
                                    isPlanar: false,
                                    colorSpaceName: .deviceRGB,
                                    bitmapFormat: [.alphaFirst, .init(rawValue: UInt(CGBitmapInfo.byteOrder32Big.rawValue))],
                                    bytesPerRow: bpr.intValue,
                                    bitsPerPixel: bpp.intValue)
        }
        guard let rep else { continue }

        if let tiff = rep.ensuredSRGBSpace().tiffRepresentation(using: .lzw, factor: 1.0) {
            currentCursor[MCCursorDictionaryRepresentationsKey] = [tiff]
        }
        currentCursor[MCCursorDictionaryPointsWideKey] = wide
        currentCursor[MCCursorDictionaryPointsHighKey] = high
        currentCursor[MCCursorDictionaryHotSpotXKey] = hotX
        currentCursor[MCCursorDictionaryHotSpotYKey] = hotY
        currentCursor[MCCursorDictionaryFrameCountKey] = fc
        currentCursor[MCCursorDictionaryFrameDuratiomKey] = fd

        convertedCursors[key] = currentCursor
    }

    if convertedCursors.count == 0 {
        mcLog("\u{1b}[1m\u{1b}[31mNo cursors to convert in file.\u{1b}[0m")
        return nil
    }

    let totalDict = NSMutableDictionary()

    totalDict[MCCursorDictionaryCursorsKey] = convertedCursors
    totalDict[MCCursorDictionaryVersionKey] = NSNumber(value: MCCursorCreatorVersion)
    totalDict[MCCursorDictionaryMinimumVersionKey] = NSNumber(value: MCCursorParserVersion)
    totalDict[MCCursorDictionaryHiDPIKey] = NSNumber(value: false)
    totalDict[MCCursorDictionaryCloudKey] = NSNumber(value: false)

    var version: Double = 0

    mcLog("\u{1b}[1mEnter metadata for cape:\u{1b}[0m")
    let author = (metadata?["author"] as? String) ?? mmGetImpl("Author" as NSString) as String
    let identifier = (metadata?["identifier"] as? String) ?? mmGetImpl("Identifier" as NSString) as String
    let name = (metadata?["name"] as? String) ?? mmGetImpl("Cape Name" as NSString) as String

    if let v = metadata?["version"] as? NSNumber {
        version = v.doubleValue
    } else {
        mcLog("Cape Version: ")
        guard let parsed = promptDouble("", 0...1000) else {
            mcLog("\u{1b}[1m\u{1b}[31mInvalid version number\u{1b}[0m")
            return nil
        }
        version = parsed
    }

    totalDict[MCCursorDictionaryAuthorKey] = author
    totalDict[MCCursorDictionaryCapeNameKey] = name
    totalDict[MCCursorDictionaryCapeVersionKey] = NSNumber(value: version)
    totalDict[MCCursorDictionaryIdentifierKey] = identifier

    return totalDict
}

// Alias mapping for cursors that share the same image data on newer macOS.
// When dumping, if a cursor returns nil or a placeholder, use the primary cursor's data.
private let cursorAliasMap: [String: String] = [
    "com.apple.coregraphics.ArrowCtx": "com.apple.coregraphics.Arrow",
    "com.apple.coregraphics.IBeamXOR": "com.apple.coregraphics.IBeam",
    "com.apple.coregraphics.ArrowS": "com.apple.coregraphics.Arrow",
    "com.apple.coregraphics.IBeamS": "com.apple.coregraphics.IBeam",
]

@_cdecl("processedCapeWithIdentifier")
public func processedCapeWithIdentifierImpl(_ identifier: NSString) -> NSDictionary? {
    guard let cape = capeWithIdentifierImpl(identifier) else { return nil }
    let dict = cape.mutableCopy() as! NSMutableDictionary

    let frameCount = (dict[MCCursorDictionaryFrameCountKey] as? NSNumber)?.uintValue ?? 0
    let representations = dict[MCCursorDictionaryRepresentationsKey] as? [Any] ?? []
    let reps = NSMutableArray()

    // Downsample animated cursors exceeding max frame count (e.g. Wait beach ball)
    if frameCount > MCMaxFrameCount {
        mcLog("  Downsampling \(identifier): \(frameCount) frames -> \(MCMaxFrameCount) frames")

        let frameDuration = (dict[MCCursorDictionaryFrameDuratiomKey] as? NSNumber)?.doubleValue ?? 0
        let adjustedDuration = frameDuration * (Double(frameCount) / Double(MCMaxFrameCount))
        dict[MCCursorDictionaryFrameCountKey] = NSNumber(value: MCMaxFrameCount)
        dict[MCCursorDictionaryFrameDuratiomKey] = NSNumber(value: adjustedDuration)

        for imageObj in representations {
            let spriteSheet = imageObj as! CGImage
            if let downsampled = mcDownsampleSpriteSheetImageImpl(spriteSheet, frameCount, MCMaxFrameCount) {
                let rep = NSBitmapImageRep(cgImage: downsampled)
                if let tiff = tiffDataForImageImpl(rep.ensuredSRGBSpace()) {
                    reps.add(tiff)
                }
            } else {
                let rep = NSBitmapImageRep(cgImage: spriteSheet)
                if let tiff = tiffDataForImageImpl(rep.ensuredSRGBSpace()) {
                    reps.add(tiff)
                }
            }
        }
    } else {
        for imageObj in representations {
            let im = imageObj as! CGImage
            let rep = NSBitmapImageRep(cgImage: im)
            if let tiff = tiffDataForImageImpl(rep.ensuredSRGBSpace()) {
                reps.add(tiff)
            }
        }
    }

    dict[MCCursorDictionaryRepresentationsKey] = reps
    return dict
}

@_cdecl("dumpCursorsToFile")
public func dumpCursorsToFileImpl(_ path: NSString, _ progress: (@convention(block) (UInt, UInt) -> Bool)?) -> Bool {
    mcLog("Dumping current cursors...")

    var originalScale: Float = 0
    CGSGetCursorScale(CGSMainConnectionID(), &originalScale)

    // Save and reset cursor scale preference to 1.0 so captured data
    // is independent of the user's current cursor scale setting (e.g. 1.5x).
    let originalScalePref = mcDefaultImpl(MCPreferencesCursorScaleKey as NSString)
    mcSetDefaultForImpl(NSNumber(value: 1.0), MCPreferencesCursorScaleKey as NSString, NSString(string: kCFPreferencesCurrentUser), NSString(string: kCFPreferencesAnyHost))
    CGSSetCursorScale(CGSMainConnectionID(), 1.0)
    CGSHideCursor(CGSMainConnectionID())

    // Cleanup — restores cursor scale preference and CGS scale
    func cleanup() {
        CGSSetCursorScale(CGSMainConnectionID(), originalScale)
        CGSShowCursor(CGSMainConnectionID())
        mcSetDefaultForImpl(originalScalePref as AnyObject?, MCPreferencesCursorScaleKey as NSString, NSString(string: kCFPreferencesCurrentUser), NSString(string: kCFPreferencesAnyHost))
    }

    let total = 11 + 43
    let cursors = NSMutableDictionary()
    var i = 0
    // Mirrors defaultCursors[] in Globals.m (unbounded C array, not importable).
    let dumpDefaultCursors = [
        "com.apple.coregraphics.Arrow",
        "com.apple.coregraphics.IBeam",
        "com.apple.coregraphics.IBeamXOR",
        "com.apple.coregraphics.Alias",
        "com.apple.coregraphics.Copy",
        "com.apple.coregraphics.Move",
        "com.apple.coregraphics.ArrowCtx",
        "com.apple.coregraphics.ArrowS",
        "com.apple.coregraphics.IBeamS",
        "com.apple.coregraphics.Wait",
        "com.apple.coregraphics.Empty",
    ]
    for key in dumpDefaultCursors {
        if let progress {
            let current = i
            if !progress(UInt(current), UInt(total)) {
                cleanup()
                return false
            }
        }
        mcLog("Gathering data for \(key)")
        var capeData = processedCapeWithIdentifierImpl(key as NSString)
        // On newer macOS, some cursors are aliases of others (e.g. ArrowCtx -> Arrow,
        // IBeamXOR -> IBeam). The system may either return nil or a tiny placeholder
        // image (e.g. 8x8 pixels) instead of real cursor data.
        // Use the primary cursor's data in both cases.
        var isPlaceholder = false
        if let capeData {
            let pw = (capeData[MCCursorDictionaryPointsWideKey] as? NSNumber)?.doubleValue ?? 0
            let ph = (capeData[MCCursorDictionaryPointsHighKey] as? NSNumber)?.doubleValue ?? 0
            // Real cursors are at least 16x16 points; smaller ones are system placeholders
            if pw <= 8 && ph <= 8 {
                isPlaceholder = true
            }
        }
        if capeData == nil || isPlaceholder {
            if let primary = cursorAliasMap[key], let primaryData = cursors[primary] as? NSDictionary {
                if isPlaceholder {
                    mcLog("  Replacing placeholder image for \(key) with \(primary) data")
                } else {
                    mcLog("  Using \(primary) data as fallback for alias \(key)")
                }
                capeData = primaryData
            }
        }
        if let capeData {
            cursors[key] = capeData
        }
        i += 1
    }

    // Start from 2: cursor 0 (Arrow) and 1 (IBeam) are already in defaultCursors[]
    for x in 2..<45 {
        if let progress {
            let current = i + x
            if !progress(UInt(current), UInt(total)) {
                cleanup()
                return false
            }
        }
        let key = "com.apple.cursor.\(x)"
        CoreCursorSet(CGSMainConnectionID(), CGSCursorID(x))

        guard let cape = processedCapeWithIdentifierImpl(key as NSString) else {
            continue
        }

        mcLog("Gathering data for \(key)")
        cursors[key] = cape
    }

    _ = progress?(UInt(total), UInt(total))

    let cape = NSMutableDictionary()
    cape[MCCursorDictionaryAuthorKey] = "Apple, Inc."
    cape[MCCursorDictionaryCapeNameKey] = "Current Cursor Dump"
    cape[MCCursorDictionaryCapeVersionKey] = NSNumber(value: 1.0)
    cape[MCCursorDictionaryCloudKey] = NSNumber(value: false)
    cape[MCCursorDictionaryCursorsKey] = cursors
    cape[MCCursorDictionaryHiDPIKey] = NSNumber(value: true)
    cape[MCCursorDictionaryIdentifierKey] = "com.sdmj76.mousecape.dump"
    cape[MCCursorDictionaryVersionKey] = NSNumber(value: MCCursorCreatorVersion)
    cape[MCCursorDictionaryMinimumVersionKey] = NSNumber(value: MCCursorParserVersion)

    cleanup()

    return cape.write(to: URL(fileURLWithPath: path as String), atomically: false)
}

@_cdecl("exportCape")
public func exportCapeImpl(_ cape: NSDictionary, _ destination: NSString) {
    let manager = FileManager.default
    try? manager.createDirectory(atPath: destination as String, withIntermediateDirectories: true, attributes: nil)

    let cursors = cape[MCCursorDictionaryCursorsKey] as? NSDictionary ?? [:]
    for (key, _) in cursors as! [AnyHashable: Any] {
        let keyStr = key as? String ?? "\(key)"
        let reps = (cursors[key] as? NSDictionary)?[MCCursorDictionaryRepresentationsKey] as? [Any] ?? []
        for (idx, repObj) in reps.enumerated() {
            guard let data = repObj as? Data else { continue }
            let fileName = "\(keyStr)_\(idx).png"
            let destPath = (destination as String as NSString).appendingPathComponent(fileName)
            try? data.write(to: URL(fileURLWithPath: destPath))
        }
    }
}