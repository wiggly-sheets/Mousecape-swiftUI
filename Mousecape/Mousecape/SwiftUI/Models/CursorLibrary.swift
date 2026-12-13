import Foundation
import CryptoKit

enum CursorLibrary {
    static func load(url: URL) -> Cape? {
        guard let data = try? Data(contentsOf: url),
              let plist = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil),
              let dict = plist as? [String: Any]
        else { return nil }

        func doubleValue(_ dict: [String: Any], _ key: String) -> Double {
            (dict[key] as? NSNumber)?.doubleValue ?? 0
        }
        func intValue(_ dict: [String: Any], _ key: String) -> Int {
            (dict[key] as? NSNumber)?.intValue ?? 0
        }

        var cursors: [CapeCursor] = []
        if let cursorDict = dict["Cursors"] as? [String: Any] {
            for (identifier, raw) in cursorDict {
                guard let entry = raw as? [String: Any] else { continue }
                let representations = (entry["Representations"] as? [Any])?.compactMap { $0 as? Data } ?? []
                cursors.append(CapeCursor(
                    identifier: identifier,
                    displayName: displayName(forIdentifier: identifier),
                    frameCount: intValue(entry, "FrameCount"),
                    frameDuration: doubleValue(entry, "FrameDuration"),
                    hotSpotX: doubleValue(entry, "HotSpotX"),
                    hotSpotY: doubleValue(entry, "HotSpotY"),
                    pointsWide: intValue(entry, "PointsWide"),
                    pointsHigh: intValue(entry, "PointsHigh"),
                    representations: representations
                ))
            }
        }
        cursors.sort { $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending }

        let stem = (url.lastPathComponent as NSString).deletingPathExtension
        return Cape(
            name: dict["CapeName"] as? String ?? stem,
            identifier: dict["Identifier"] as? String ?? stem,
            author: dict["Author"] as? String ?? "",
            capeVersion: doubleValue(dict, "CapeVersion"),
            hiDPI: (dict["HiDPI"] as? NSNumber)?.boolValue ?? false,
            cursors: cursors,
            fileURL: url
        )
    }

    static func scan(directory: URL) -> [Cape] {
        let files = (try? FileManager.default.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        )) ?? []
        return files
            .filter { $0.pathExtension.lowercased() == "cape" }
            .compactMap { load(url: $0) }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    static func save(_ cape: Cape, to url: URL) throws {
        let data = try PropertyListSerialization.data(
            fromPropertyList: cape.plistDictionary(),
            format: .binary,
            options: 0
        )
        try data.write(to: url, options: .atomic)
    }

    static let importableExtensions: Set<String> = [
        "cape", "cur", "ani", "inf", "cursor",
        "svg", "png", "jpg", "jpeg", "gif", "tiff", "tif", "heic", "webp", "bmp",
    ]

    /// Stable fingerprint of cursor content only (not name/identifier/file),
    /// used to skip duplicate imports while keeping edited variants.
    static func contentHash(of cape: Cape) -> String {
        var data = Data()
        data.append(cape.hiDPI ? UInt8(1) : UInt8(0))
        for cursor in cape.cursors.sorted(by: { $0.identifier < $1.identifier }) {
            data.append(contentsOf: cursor.identifier.utf8)
            data.append(0xFF)
            data.append(contentsOf: "\(cursor.frameCount)|\(cursor.frameDuration.bitPattern)|\(cursor.hotSpotX.bitPattern)|\(cursor.hotSpotY.bitPattern)|\(cursor.pointsWide)|\(cursor.pointsHigh)\n".utf8)
            for representation in cursor.representations {
                var count = UInt64(representation.count).littleEndian
                withUnsafeBytes(of: &count) { data.append(contentsOf: $0) }
                data.append(representation)
            }
        }
        return SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    static func batchCandidates(in folder: URL) -> [URL] {
        let enumerator = FileManager.default.enumerator(
            at: folder,
            includingPropertiesForKeys: [.isRegularFileKey],
            options: [.skipsHiddenFiles]
        )
        var urls: [URL] = []
        while let url = enumerator?.nextObject() as? URL {
            guard importableExtensions.contains(url.pathExtension.lowercased()) else { continue }
            let isRegular = (try? url.resourceValues(forKeys: [.isRegularFileKey]))?.isRegularFile ?? false
            if isRegular { urls.append(url) }
        }
        return urls.sorted { $0.path < $1.path }
    }


    /// Display names mirror cursorMap() in mousecloak/MCDefs.m.
    static func displayName(forIdentifier identifier: String) -> String {
        displayNames[identifier] ?? identifier
    }

    static let displayNames: [String: String] = [
        "com.apple.coregraphics.Arrow": "Arrow",
        "com.apple.coregraphics.IBeam": "IBeam",
        "com.apple.coregraphics.IBeamXOR": "IBeamXOR",
        "com.apple.coregraphics.Alias": "Alias",
        "com.apple.coregraphics.Copy": "Copy",
        "com.apple.coregraphics.Move": "Move",
        "com.apple.coregraphics.ArrowCtx": "Ctx Arrow",
        "com.apple.coregraphics.ArrowS": "Arrow Small",
        "com.apple.coregraphics.IBeamS": "IBeam Small",
        "com.apple.coregraphics.Wait": "Wait",
        "com.apple.coregraphics.Empty": "Empty",
        "com.apple.cursor.2": "Link",
        "com.apple.cursor.3": "Forbidden",
        "com.apple.cursor.4": "Busy",
        "com.apple.cursor.5": "Copy Drag",
        "com.apple.cursor.7": "Crosshair",
        "com.apple.cursor.8": "Crosshair 2",
        "com.apple.cursor.9": "Camera 2",
        "com.apple.cursor.10": "Camera",
        "com.apple.cursor.11": "Closed",
        "com.apple.cursor.12": "Open",
        "com.apple.cursor.13": "Pointing",
        "com.apple.cursor.14": "Counting Up",
        "com.apple.cursor.15": "Counting Down",
        "com.apple.cursor.16": "Counting Up/Down",
        "com.apple.cursor.17": "Resize W",
        "com.apple.cursor.18": "Resize E",
        "com.apple.cursor.19": "Resize W-E",
        "com.apple.cursor.20": "Cell XOR",
        "com.apple.cursor.21": "Resize N",
        "com.apple.cursor.22": "Resize S",
        "com.apple.cursor.23": "Resize N-S",
        "com.apple.cursor.24": "Ctx Menu",
        "com.apple.cursor.25": "Poof",
        "com.apple.cursor.26": "IBeam H.",
        "com.apple.cursor.27": "Window E",
        "com.apple.cursor.28": "Window E-W",
        "com.apple.cursor.29": "Window NE",
        "com.apple.cursor.30": "Window NE-SW",
        "com.apple.cursor.31": "Window N",
        "com.apple.cursor.32": "Window N-S",
        "com.apple.cursor.33": "Window NW",
        "com.apple.cursor.34": "Window NW-SE",
        "com.apple.cursor.35": "Window SE",
        "com.apple.cursor.36": "Window S",
        "com.apple.cursor.37": "Window SW",
        "com.apple.cursor.38": "Window W",
        "com.apple.cursor.39": "Resize Square",
        "com.apple.cursor.40": "Help",
        "com.apple.cursor.41": "Cell",
        "com.apple.cursor.42": "Zoom In",
        "com.apple.cursor.43": "Zoom Out",
    ]
}
