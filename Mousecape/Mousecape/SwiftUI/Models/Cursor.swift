import AppKit
import Foundation

struct CapeCursor: Identifiable, Hashable, Sendable {
    var identifier: String
    var displayName: String
    var frameCount: Int
    var frameDuration: Double
    var hotSpotX: Double
    var hotSpotY: Double
    var pointsWide: Int
    var pointsHigh: Int
    var representations: [Data]

    var id: String { identifier }

    var previewImage: NSImage? {
        guard let data = representations.first else { return nil }
        return NSImage(data: data)
    }
}

struct Cape: Identifiable, Sendable {
    var name: String
    var identifier: String
    var author: String
    var capeVersion: Double
    var hiDPI: Bool
    var cursors: [CapeCursor]
    var fileURL: URL

    var id: String { fileURL.path }

    /// Filename stem. Per-appearance preferences and the login daemon
    /// resolve capes by stem (listen.m builds "<stem>.cape").
    var fileStem: String {
        (fileURL.lastPathComponent as NSString).deletingPathExtension
    }

    func cursor(forIdentifier identifier: String) -> CapeCursor? {
        cursors.first(where: { $0.identifier == identifier })
    }

    var arrowCursor: CapeCursor? {
        cursor(forIdentifier: "com.apple.coregraphics.Arrow") ?? cursors.first
    }

    func plistDictionary() -> [String: Any] {
        var cursorDict: [String: Any] = [:]
        for cursor in cursors {
            cursorDict[cursor.identifier] = [
                "FrameCount": NSNumber(value: cursor.frameCount),
                "FrameDuration": NSNumber(value: cursor.frameDuration),
                "HotSpotX": NSNumber(value: cursor.hotSpotX),
                "HotSpotY": NSNumber(value: cursor.hotSpotY),
                "PointsWide": NSNumber(value: cursor.pointsWide),
                "PointsHigh": NSNumber(value: cursor.pointsHigh),
                "Representations": cursor.representations,
            ]
        }
        return [
            "Version": "2.0",
            "MinimumVersion": "2.0",
            "Author": author,
            "Identifier": identifier,
            "CapeName": name,
            "CapeVersion": NSNumber(value: capeVersion),
            "Cloud": NSNumber(value: false),
            "HiDPI": NSNumber(value: hiDPI),
            "Cursors": cursorDict,
        ]
    }
}
