import AppKit
import CoreGraphics
import Foundation
import Testing
@testable import MousecapeEngine

@Suite struct RepresentationDecodingTests {
    private func makeBitmapData() -> Data {
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil,
                                   pixelsWide: 2,
                                   pixelsHigh: 2,
                                   bitsPerSample: 8,
                                   samplesPerPixel: 4,
                                   hasAlpha: true,
                                   isPlanar: false,
                                   colorSpaceName: .deviceRGB,
                                   bytesPerRow: 0,
                                   bitsPerPixel: 0)!
        return rep.representation(using: .png, properties: [:])!
    }

    @Test func dataRepresentationDecodesAsBitmapNotCGImage() {
        guard let decoded = decodeCapeRepresentation(makeBitmapData()) else {
            Issue.record("Data representation failed to decode")
            return
        }
        #expect(decoded.isCGImage == false)
        #expect(decoded.rep.pixelsWide == 2)
        #expect(decoded.rep.pixelsHigh == 2)
    }

    @Test func cgImageRepresentationDecodesAsCGImage() {
        let source = NSBitmapImageRep(data: makeBitmapData())!
        guard let cgImage = source.cgImage,
              let decoded = decodeCapeRepresentation(cgImage) else {
            Issue.record("CGImage representation failed to decode")
            return
        }
        #expect(decoded.isCGImage == true)
        #expect(decoded.rep.pixelsWide == 2)
        #expect(decoded.rep.pixelsHigh == 2)
    }

    @Test func invalidRepresentationReturnsNil() {
        #expect(decodeCapeRepresentation("not an image") == nil)
    }
}
