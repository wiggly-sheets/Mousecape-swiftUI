//
//  CursorImport.swift
//  mousecloak
//
//  Converts cursors from other formats into .cape files:
//  - MaCursor themes (.cursor, an XML plist) written by the MaCursor app
//  - Windows cursor schemes (.cur/.ani files, optionally described by an .inf)
//
//  The .cape writer in create.m stores image data that apply.m decodes with
//  NSBitmapImageRep, which reads both PNG and TIFF, so PNG representations
//  from MaCursor carry over unchanged.
//

import Foundation
import AppKit
import ImageIO

enum CursorImportError: LocalizedError {
    case unreadableFile(String)
    case invalidMacursorTheme(String)
    case noConvertibleCursors(String)

    var errorDescription: String? {
        switch self {
        case .unreadableFile(let path):
            return "Could not read file at \(path)"
        case .invalidMacursorTheme(let reason):
            return "Invalid MaCursor theme: \(reason)"
        case .noConvertibleCursors(let reason):
            return "No cursors could be converted: \(reason)"
        }
    }
}

struct CursorImportResult {
    var outputPath: String
    var warnings: [String]
}

/// Reads a cursor file with a size cap, rejecting directories and special files.
func loadCursorFileData(_ path: String) throws -> Data {
    let attributes = try FileManager.default.attributesOfItem(atPath: path)
    guard (attributes[.type] as? FileAttributeType) == .typeRegular,
          let size = attributes[.size] as? NSNumber, size.intValue <= 256 * 1024 * 1024 else {
        throw CursorImportError.unreadableFile(path)
    }
    return try Data(contentsOf: URL(fileURLWithPath: path))
}

// MARK: - MaCursor (.cursor) conversion

/// Converts a MaCursor theme file (.cursor plist) into a .cape file.
///
/// The two formats are near-identical plists; conversion renames the
/// MaCursor keys (Creator/ThemeName/ThemeVersion) to cape keys
/// (Author/CapeName/CapeVersion) and adds the cape version fields.
func convertMacursorCape(at inputPath: String, to outputPath: String) throws -> CursorImportResult {
    let data = try loadCursorFileData(inputPath)
    let plistObject = try PropertyListSerialization.propertyList(from: data, options: [], format: nil)
    guard let theme = plistObject as? [String: Any], let cursors = theme["Cursors"] as? [String: Any] else {
        throw CursorImportError.invalidMacursorTheme("missing Cursors dictionary")
    }
    if cursors.isEmpty {
        throw CursorImportError.invalidMacursorTheme("Cursors dictionary is empty")
    }

    var warnings: [String] = []
    var convertedCursors: [String: Any] = [:]
    for (identifier, value) in cursors {
        guard let cursor = value as? [String: Any],
              let representations = cursor["Representations"] as? [Data],
              !representations.isEmpty else {
            warnings.append("Skipped \(identifier): no image representations")
            continue
        }
        convertedCursors[identifier] = cursor
    }
    guard !convertedCursors.isEmpty else {
        throw CursorImportError.noConvertibleCursors("no MaCursor cursor had image representations")
    }

    let stem = ((inputPath as NSString).deletingPathExtension as NSString).lastPathComponent
    var cape: [String: Any] = [
        "Version": "2.0",
        "MinimumVersion": "2.0",
        "Cloud": false,
        "Cursors": convertedCursors,
        "Identifier": theme["Identifier"] as? String ?? stem,
        "CapeName": theme["ThemeName"] as? String ?? stem,
        "Author": theme["Creator"] as? String ?? "Unknown",
        "CapeVersion": (theme["ThemeVersion"] as? NSNumber)?.doubleValue ?? (theme["ThemeVersion"] as? String).flatMap { Double($0) } ?? 1.0,
        "HiDPI": (theme["HiDPI"] as? NSNumber)?.boolValue ?? false,
    ]

    // MaCursor themes made from a Tahoe cursor may lack the doubled-size
    // ArrowS/IBeamS variants; synthesize them like MaCursor itself does.
    for (source, derived) in [("com.apple.coregraphics.Arrow", "com.apple.coregraphics.ArrowS"),
                               ("com.apple.coregraphics.IBeam", "com.apple.coregraphics.IBeamS")] {
        if convertedCursors[derived] == nil, var cursor = convertedCursors[source] as? [String: Any] {
            let wide = (cursor["PointsWide"] as? NSNumber)?.doubleValue ?? 0
            let high = (cursor["PointsHigh"] as? NSNumber)?.doubleValue ?? 0
            guard wide > 0, high > 0 else { continue }
            cursor["PointsWide"] = wide * 2
            cursor["PointsHigh"] = high * 2
            convertedCursors[derived] = cursor
            cape["Cursors"] = convertedCursors
            warnings.append("Synthesized \(derived) from \(source)")
        }
    }

    let outData = try PropertyListSerialization.data(fromPropertyList: cape, format: .binary, options: 0)
    try outData.write(to: URL(fileURLWithPath: outputPath), options: [.atomic])
    return CursorImportResult(outputPath: outputPath, warnings: warnings)
}

// MARK: - Windows (.cur/.ani) conversion

/// Maps a Windows cursor role or file stem to a macOS cursor identifier.
/// Keys are lowercased with spaces, underscores, and hyphens removed.
let windowsRoleIdentifiers: [String: String] = [
    "arrow": "com.apple.coregraphics.Arrow",
    "normal": "com.apple.coregraphics.Arrow",
    "default": "com.apple.coregraphics.Arrow",
    "uparrow": "com.apple.coregraphics.Arrow",
    "person": "com.apple.coregraphics.Arrow",
    "help": "com.apple.cursor.40",
    "appstarting": "com.apple.cursor.4",
    "wait": "com.apple.coregraphics.Wait",
    "busy": "com.apple.coregraphics.Wait",
    "crosshair": "com.apple.cursor.7",
    "cross": "com.apple.cursor.7",
    "ibeam": "com.apple.coregraphics.IBeam",
    "text": "com.apple.coregraphics.IBeam",
    "nwpen": "com.apple.cursor.41",
    "pen": "com.apple.cursor.41",
    "no": "com.apple.cursor.3",
    "notallowed": "com.apple.cursor.3",
    "unavailable": "com.apple.cursor.3",
    "sizens": "com.apple.cursor.23",
    "sizewe": "com.apple.cursor.19",
    "sizeew": "com.apple.cursor.19",
    "sizenesw": "com.apple.cursor.30",
    "sizenwse": "com.apple.cursor.34",
    "sizeall": "com.apple.coregraphics.Move",
    "move": "com.apple.coregraphics.Move",
    "hand": "com.apple.cursor.13",
    "link": "com.apple.cursor.2",
    "pin": "com.apple.cursor.2",
    "working": "com.apple.cursor.4",
    "workinginbackground": "com.apple.cursor.4",
    "precision": "com.apple.cursor.7",
    "handwriting": "com.apple.cursor.41",
    "vertical": "com.apple.cursor.23",
    "horizontal": "com.apple.cursor.19",
    "diagonal1": "com.apple.cursor.34",
    "diagonal2": "com.apple.cursor.30",
    "alternate": "com.apple.coregraphics.Arrow",
]

func windowsCursorIdentifier(forRoleOrStem raw: String) -> String? {
    let key = raw.lowercased()
        .replacingOccurrences(of: " ", with: "")
        .replacingOccurrences(of: "_", with: "")
        .replacingOccurrences(of: "-", with: "")
    return windowsRoleIdentifiers[key]
}

struct ParsedWindowsCursor {
    var frameImages: [Data]      // PNG data, one per frame
    var hotSpotX: Double
    var hotSpotY: Double
    var pointsWide: Double
    var pointsHigh: Double
    var frameDuration: Double    // Average seconds per frame; 0 for static
}

func le16(_ data: Data, _ offset: Int) -> Int {
    Int(data.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: offset, as: UInt16.self) }.littleEndian)
}

func le32(_ data: Data, _ offset: Int) -> Int {
    Int(data.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: offset, as: UInt32.self) }.littleEndian)
}

/// Parses a single-frame .cur file. Chooses the largest PNG entry when
/// present, otherwise decodes the largest BMP/DIB entry.
func parseWindowsCUR(_ data: Data) throws -> ParsedWindowsCursor {
    let count = le16(data, 4)
    guard count > 0 else { throw CursorImportError.noConvertibleCursors("empty CUR") }
    struct Entry { var width: Int; var height: Int; var hotX: Double; var hotY: Double; var size: Int; var offset: Int }
    var entries: [Entry] = []
    for index in 0..<count {
        let base = 6 + index * 16
        guard base + 16 <= data.count else { break }
        func byteOr256(_ at: Int) -> Int { let b = data[at]; return b == 0 ? 256 : Int(b) }
        let entry = Entry(
            width: byteOr256(base), height: byteOr256(base + 1),
            hotX: Double(le16(data, base + 4)), hotY: Double(le16(data, base + 6)),
            size: le32(data, base + 8), offset: le32(data, base + 12))
        guard entry.size > 0, entry.offset >= 0, entry.offset + entry.size <= data.count else { continue }
        entries.append(entry)
    }
    guard !entries.isEmpty else { throw CursorImportError.noConvertibleCursors("no valid CUR entries") }
    func entryData(_ entry: Entry) -> Data { data.subdata(in: entry.offset..<(entry.offset + entry.size)) }
    func isPNG(_ entry: Entry) -> Bool {
        entry.size >= 8 && data[entry.offset..<entry.offset + 8].elementsEqual([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])
    }
    // Prefer the largest decodable PNG entry, then BMP/DIB entries largest first.
    for entry in entries.filter(isPNG).sorted(by: { $0.width * $0.height > $1.width * $1.height }) {
        let pngData = entryData(entry)
        guard let source = CGImageSourceCreateWithData(pngData as CFData, nil),
              CGImageSourceGetCount(source) > 0,
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { continue }
        return ParsedWindowsCursor(frameImages: [pngData], hotSpotX: entry.hotX, hotSpotY: entry.hotY,
            pointsWide: Double(image.width), pointsHigh: Double(image.height), frameDuration: 0)
    }
    for entry in entries.sorted(by: { $0.width * $0.height > $1.width * $1.height }) {
        if let pngData = try? decodeWindowsDIBToPNG(entryData(entry)) {
            return ParsedWindowsCursor(frameImages: [pngData], hotSpotX: entry.hotX, hotSpotY: entry.hotY,
                pointsWide: Double(entry.width), pointsHigh: Double(entry.height), frameDuration: 0)
        }
    }
    throw CursorImportError.noConvertibleCursors("no decodable CUR image entry")
}

/// Decodes a BMP/DIB cursor image (XOR mask plus AND transparency mask)
/// into PNG data. Supports uncompressed 24- and 32-bpp DIBs.
func decodeWindowsDIBToPNG(_ data: Data) throws -> Data {
    guard data.count >= 40 else { throw CursorImportError.noConvertibleCursors("DIB image too small") }
    let headerSize = le32(data, 0)
    let width = le32(data, 4)
    let signedHeight = Int32(bitPattern: UInt32(truncatingIfNeeded: le32(data, 8)))
    let height = abs(Int(signedHeight)) / 2 // Stored height covers XOR + AND masks
    let bpp = le16(data, 14)
    let compression = le32(data, 16)
    guard headerSize >= 40, width > 0, width <= 4096, height > 0, height <= 4096, compression == 0, bpp == 24 || bpp == 32 else {
        throw CursorImportError.noConvertibleCursors("unsupported DIB format (bpp \(bpp))")
    }
    let bytesPerPixel = bpp / 8
    let xorRowStride = ((width * bytesPerPixel + 3) / 4) * 4
    let xorStart = headerSize + (bpp <= 8 ? ((1 << bpp) * 4) : 0)
    guard xorStart >= 0, xorStart + xorRowStride * height <= data.count else {
        throw CursorImportError.noConvertibleCursors("truncated DIB pixel data")
    }
    let andStart = xorStart + xorRowStride * height
    let andRowStride = ((width + 31) / 32) * 4

    var pixels = Data(count: width * height * 4)
    for row in 0..<height {
        // DIB rows are stored bottom-up.
        let srcRow = height - 1 - row
        let xorOffset = xorStart + srcRow * xorRowStride
        let andOffset = andStart + srcRow * andRowStride
        for x in 0..<width {
            let src = xorOffset + x * bytesPerPixel
            guard src + bytesPerPixel <= data.count else { continue }
            let dst = (row * width + x) * 4
            pixels[dst] = data[src + 2]     // R
            pixels[dst + 1] = data[src + 1] // G
            pixels[dst + 2] = data[src]     // B
            var alpha: UInt8 = 255
            if bpp == 32 {
                alpha = data[src + 3]
            }
            if andStart < data.count {
                let byte = andOffset + x / 8
                if byte < data.count, data[byte] & (1 << (7 - x % 8)) != 0 { alpha = 0 }
            }
            pixels[dst + 3] = alpha
        }
    }
    guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: height,
                                     bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                     colorSpaceName: NSColorSpaceName.deviceRGB, bytesPerRow: width * 4, bitsPerPixel: 32),
          let plane = rep.bitmapData else {
        throw CursorImportError.noConvertibleCursors("failed to encode decoded cursor image")
    }
    plane.update(from: pixels.withUnsafeBytes { $0.baseAddress!.assumingMemoryBound(to: UInt8.self) }, count: pixels.count)
    guard let png = rep.representation(using: .png, properties: [:]) else {
        throw CursorImportError.noConvertibleCursors("failed to encode decoded cursor image")
    }
    return png
}

/// Parses an animated .ani file (RIFF/ACUR) into frames.
func parseWindowsANI(_ data: Data) throws -> ParsedWindowsCursor {
    func fourCC(_ offset: Int) -> String { String(decoding: data[offset..<offset + 4], as: UTF8.self) }
    guard data.count >= 12, fourCC(0) == "RIFF", fourCC(8) == "ACON" || fourCC(8) == "ACUR" else {
        throw CursorImportError.noConvertibleCursors("not an .ani file")
    }
    var frameImages: [Data] = []
    var hotspot: (Double, Double)?
    var size: (Double, Double)?
    var rates: [Int] = [] // Per-frame durations in jiffies (1/60 s)
    let end = data.count
    var offset = 12
    while offset + 8 <= end {
        let chunkID = fourCC(offset)
        let chunkSize = le32(data, offset + 4)
        let bodyStart = offset + 8
        let bodyEnd = min(bodyStart + chunkSize, data.count)
        switch chunkID {
        case "rate":
            let rateCount = min(chunkSize / 4, (bodyEnd - bodyStart) / 4)
            rates = (0..<rateCount).map { le32(data, bodyStart + $0 * 4) }
        case "fram", "LIST":
            // Frames live in a bare "fram" chunk or a LIST chunk whose
            // type is "fram" (the usual ACON layout).
            if chunkID == "LIST" {
                guard bodyStart + 4 <= bodyEnd, fourCC(bodyStart) == "fram" else { break }
            }
            var inner = chunkID == "LIST" ? bodyStart + 4 : bodyStart
            while inner + 8 <= bodyEnd {
                if frameImages.count >= 512 { break }
                let innerID = fourCC(inner)
                let innerSize = le32(data, inner + 4)
                if innerID == "icon" {
                    let iconData = data.subdata(in: inner + 8..<min(inner + 8 + innerSize, data.count))
                    if let frame = try? parseWindowsCUR(iconData), let firstFrame = frame.frameImages.first {
                        frameImages.append(firstFrame)
                        if hotspot == nil { hotspot = (frame.hotSpotX, frame.hotSpotY); size = (frame.pointsWide, frame.pointsHigh) }
                    }
                }
                inner += 8 + innerSize + (innerSize % 2)
            }
        default:
            break
        }
        offset = bodyStart + chunkSize + (chunkSize % 2)
    }
    guard !frameImages.isEmpty, let hotspot, let size else {
        throw CursorImportError.noConvertibleCursors(".ani file has no frames")
    }
    // The cape format stores one duration per cursor, so resample frames
    // onto a shared GCD tick of the per-frame rates to keep pacing.
    var sourceImages = frameImages
    let frameCount = sourceImages.count
    let totalJiffies = rates.reduce(0, +)
    var effectiveRates: [Int]
    if rates.count >= frameCount, rates.allSatisfy({ $0 > 0 }) {
        effectiveRates = Array(rates.prefix(frameCount))
    } else {
        let average = frameCount > 0 ? totalJiffies / frameCount : 0
        effectiveRates = Array(repeating: average > 0 ? average : 6, count: frameCount)
    }
    if sourceImages.count > 512 {
        sourceImages = Array(sourceImages.prefix(512))
        effectiveRates = Array(effectiveRates.prefix(512))
    }
    func gcd(_ a: Int, _ b: Int) -> Int { b == 0 ? a : gcd(b, a % b) }
    var tick = effectiveRates.reduce(0, gcd)
    if tick <= 0 { tick = 6 }
    func repeats(for tickValue: Int) -> [Int] {
        effectiveRates.map { max(1, ($0 + tickValue / 2) / tickValue) }
    }
    var frameRepeats = repeats(for: tick)
    while frameRepeats.reduce(0, +) > 512 {
        tick *= 2
        frameRepeats = repeats(for: tick)
    }
    var expandedImages: [Data] = []
    for (index, image) in sourceImages.enumerated() {
        expandedImages.append(contentsOf: Array(repeating: image, count: frameRepeats[index]))
    }
    let duration = Double(tick) / 60.0
    return ParsedWindowsCursor(frameImages: expandedImages, hotSpotX: hotspot.0, hotSpotY: hotspot.1,
                               pointsWide: size.0, pointsHigh: size.1, frameDuration: duration)
}

/// Parses the [Scheme.Cur] section of a Windows .inf scheme file.
/// Returns role name -> file name (last path component).
func parseWindowsINF(at path: String) -> [String: String] {
    guard let fileData = try? loadCursorFileData(path) else { return [:] }
    var decoded: String?
    if fileData.starts(with: [0xFF, 0xFE]) || fileData.starts(with: [0xFE, 0xFF]) {
        decoded = String(data: fileData, encoding: .utf16)
    }
    if decoded == nil { decoded = String(data: fileData, encoding: .utf8) }
    if decoded == nil { decoded = String(data: fileData, encoding: .utf16) }
    if decoded == nil { decoded = String(data: fileData, encoding: .windowsCP1252) }
    guard var text = decoded else { return [:] }
    if text.hasPrefix("\u{FEFF}") { text.removeFirst() }
    var result: [String: String] = [:]
    var inScheme = false
    for rawLine in text.components(separatedBy: .newlines) {
        let line = rawLine.trimmingCharacters(in: .whitespaces)
        if line.hasPrefix("[") {
            inScheme = line.lowercased().hasPrefix("[scheme.cur]")
            continue
        }
        guard inScheme else { continue }
        guard let eq = line.firstIndex(of: "=") else {
            // Standard scheme INFs list bare filenames under [Scheme.Cur]
            // with no role= prefix; the file stem is the role.
            let bare = line.trimmingCharacters(in: CharacterSet(charactersIn: "\""))
            let bareLower = bare.lowercased()
            guard bareLower.hasSuffix(".cur") || bareLower.hasSuffix(".ani") else { continue }
            let stem = (bare as NSString).deletingPathExtension
            result[stem] = (bare as NSString).lastPathComponent
            continue
        }
        let role = line[..<eq].trimmingCharacters(in: .whitespaces)
        var value = line[line.index(after: eq)...].trimmingCharacters(in: .whitespaces)
        if let comma = value.firstIndex(of: ",") { value = String(value[..<comma]) }
        value = value.trimmingCharacters(in: CharacterSet(charactersIn: "\""))
        let lower = value.lowercased()
        guard lower.hasSuffix(".cur") || lower.hasSuffix(".ani"), !role.isEmpty, role.lowercased() != "name" else { continue }
        let fileName = value.components(separatedBy: CharacterSet(charactersIn: "\\/")).last ?? value
        result[role] = fileName
    }
    return result
}

/// Converts a Windows cursor scheme (folder of .cur/.ani files, a single
/// .cur/.ani file, or an .inf scheme) into a .cape file.
func convertWindowsCape(at inputPath: String, infPath: String?, to outputPath: String) throws -> CursorImportResult {
    let fm = FileManager.default
    var entries: [(role: String, path: String)] = []
    let effectiveINF = infPath ?? (inputPath.lowercased().hasSuffix(".inf") ? inputPath : nil)

    if let inf = effectiveINF {
        let scheme = parseWindowsINF(at: inf)
        let baseDir = (inf as NSString).deletingLastPathComponent
        for (role, fileName) in scheme {
            entries.append((role, (baseDir as NSString).appendingPathComponent(fileName)))
        }
    } else if (try? fm.attributesOfItem(atPath: inputPath))?[.type] as? FileAttributeType == .typeDirectory {
        let dir = URL(fileURLWithPath: inputPath)
        let files = ((try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? [])
            .filter { ["cur", "ani"].contains($0.pathExtension.lowercased()) }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
        entries = files.map { ($0.deletingPathExtension().lastPathComponent, $0.path) }
    } else {
        entries = [(((inputPath as NSString).deletingPathExtension as NSString).lastPathComponent, inputPath)]
    }

    var warnings: [String] = []
    var cursors: [String: Any] = [:]
    for entry in entries {
        let stem = ((entry.path as NSString).deletingPathExtension as NSString).lastPathComponent
        guard let identifier = windowsCursorIdentifier(forRoleOrStem: entry.role) ?? windowsCursorIdentifier(forRoleOrStem: stem) else {
            warnings.append("Skipped \(stem): no macOS cursor mapping for role \(entry.role)")
            continue
        }
        // Several Windows roles share one macOS cursor (Normal, Alternate
        // and Person all map to Arrow). Prefer the canonical role.
        let preferred = ["normal", "arrow", "default"].contains(entry.role.lowercased())
        if cursors[identifier] != nil && !preferred { continue }
        guard let data = try? loadCursorFileData(entry.path) else {
            warnings.append("Skipped \(stem): could not read file")
            continue
        }
        do {
            let parsed = entry.path.lowercased().hasSuffix(".ani") ? try parseWindowsANI(data) : try parseWindowsCUR(data)
            cursors[identifier] = [
                "FrameCount": parsed.frameImages.count,
                "FrameDuration": parsed.frameDuration,
                "HotSpotX": parsed.hotSpotX,
                "HotSpotY": parsed.hotSpotY,
                "PointsWide": parsed.pointsWide,
                "PointsHigh": parsed.pointsHigh,
                "Representations": parsed.frameImages,
            ]
        } catch {
            warnings.append("Skipped \(stem): \(error.localizedDescription)")
        }
    }
    guard !cursors.isEmpty else {
        throw CursorImportError.noConvertibleCursors("no .cur/.ani file mapped to a macOS cursor")
    }

    let stem = (((effectiveINF ?? inputPath) as NSString).deletingPathExtension as NSString).lastPathComponent
    let cape: [String: Any] = [
        "Version": "2.0",
        "MinimumVersion": "2.0",
        "Cloud": false,
        "Cursors": cursors,
        "Identifier": stem.lowercased().replacingOccurrences(of: " ", with: "."),
        "CapeName": stem,
        "Author": "Unknown",
        "CapeVersion": 1.0,
        "HiDPI": false,
    ]
    let outData = try PropertyListSerialization.data(fromPropertyList: cape, format: .binary, options: 0)
    try outData.write(to: URL(fileURLWithPath: outputPath), options: [.atomic])
    return CursorImportResult(outputPath: outputPath, warnings: warnings)
}
