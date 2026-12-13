import AppKit
import SwiftUI

/// Plays a cursor's frames when it is animated (frameDuration > 0);
/// otherwise shows the first representation.
struct AnimatingCursorView: View {
    let cursor: CapeCursor

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var isAnimated: Bool {
        !reduceMotion
            && cursor.frameCount > 1
            && cursor.frameDuration > 0
            && cursor.representations.count > 1
    }

    var body: some View {
        if isAnimated {
            TimelineView(.periodic(from: .now, by: cursor.frameDuration)) { context in
                Image(nsImage: frameImage(at: context.date))
                    .resizable()
                    .scaledToFit()
            }
        } else if let image = cursor.previewImage {
            Image(nsImage: image)
                .resizable()
                .scaledToFit()
        }
    }

    private func frameImage(at date: Date) -> NSImage {
        let index = Int(date.timeIntervalSinceReferenceDate / cursor.frameDuration) % cursor.representations.count
        return NSImage(data: cursor.representations[index]) ?? NSImage()
    }
}
