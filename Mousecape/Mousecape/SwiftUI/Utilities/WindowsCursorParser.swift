import AppKit
import CoreGraphics
import Foundation
import ImageIO

struct WindowsCursorParseResult {
    var image: CGImage
    var frameCount: Int
    var frameDuration: TimeInterval
    var width: Int
    var height: Int
    var hotSpotX: Double
    var hotSpotY: Double
}

/// QuickLook/Thumbnail API. Decoding reuses the parsers in
/// mousecloak/CursorImport.swift, which is compiled into those targets too.
enum WindowsCursorParser {
    static func parse(fileURL: URL) throws -> WindowsCursorParseResult {
        let data = try Data(contentsOf: fileURL)
        let parsed: ParsedWindowsCursor
        switch fileURL.pathExtension.lowercased() {
        case "ani":
            parsed = try parseWindowsANI(data)
        default:
            parsed = try parseWindowsCUR(data)
        }

        var frames: [CGImage] = []
        for frameData in parsed.frameImages {
            guard let source = CGImageSourceCreateWithData(frameData as CFData, nil),
                  let image = CGImageSourceCreateImageAtIndex(source, 0, nil)
            else { continue }
            frames.append(image)
        }
        guard let first = frames.first else {
            throw CursorImportError.noConvertibleCursors("no decodable frames in \(fileURL.lastPathComponent)")
        }

        let width = Int(parsed.pointsWide)
        let height = Int(parsed.pointsHigh)
        let image: CGImage
        if frames.count == 1 || width <= 0 || height <= 0 {
            image = first
        } else if let stacked = stackedImage(frames: frames, width: width, height: height) {
            image = stacked
        } else {
            image = first
        }

        return WindowsCursorParseResult(
            image: image,
            frameCount: frames.count,
            frameDuration: parsed.frameDuration > 0 ? parsed.frameDuration : 1.0 / 60.0,
            width: frames.first.map { $0.width } ?? width,
            height: frames.first.map { $0.height } ?? height,
            hotSpotX: parsed.hotSpotX,
            hotSpotY: parsed.hotSpotY
        )
    }

    /// Frames stacked vertically, frame 0 at the top. Matches the cropping
    /// convention used by the QuickLook and Thumbnail providers.
    private static func stackedImage(frames: [CGImage], width: Int, height: Int) -> CGImage? {
        let totalHeight = height * frames.count
        guard let context = CGContext(
            data: nil,
            width: width,
            height: totalHeight,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        for (index, frame) in frames.enumerated() {
            let y = totalHeight - (index + 1) * height
            context.draw(frame, in: CGRect(x: 0, y: y, width: width, height: height))
        }
        return context.makeImage()
    }
}
