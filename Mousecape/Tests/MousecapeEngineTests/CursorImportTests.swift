import Foundation
import Testing
@testable import MousecapeEngine

// 1x1 transparent PNG.
let onePixelPNG = Data(base64Encoded: "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8Xw8AAwMCAO+ip1sAAAAASUVORK5CYII=")!

func makeCUR(png: Data, hotX: UInt16, hotY: UInt16) -> Data {
    var data = Data(count: 22)
    data[3] = 2 // type: cursor
    data[4] = 1 // count (le16 low byte)
    data[6] = 1 // width 1 (0 would mean 256)
     data[7] = 1 // height 1
    data[10] = UInt8(hotX & 0xff); data[11] = UInt8(hotX >> 8)
    data[12] = UInt8(hotY & 0xff); data[13] = UInt8(hotY >> 8)
    let size = png.count
    data[14] = UInt8(size & 0xff); data[15] = UInt8((size >> 8) & 0xff)
    data[16] = UInt8((size >> 16) & 0xff); data[17] = UInt8((size >> 24) & 0xff)
    data[18] = 22 // offset le32 = 22
    data.append(png)
    return data
}

@Suite struct CursorImportTests {
    @Test func littleEndianReaders() {
        let d = Data([0x34, 0x12, 0x78, 0x56, 0xbc, 0x9a, 0x00, 0x00])
        #expect(le16(d, 0) == 0x1234)
        #expect(le32(d, 0) == 0x56781234)
        #expect(le32(d, 4) == 0x00009abc)
    }

    @Test func parsesSingleFramePNGCursor() throws {
        let parsed = try parseWindowsCUR(makeCUR(png: onePixelPNG, hotX: 3, hotY: 5))
        #expect(parsed.frameImages.count == 1)
        #expect(parsed.frameImages[0] == onePixelPNG)
        #expect(parsed.hotSpotX == 3)
        #expect(parsed.hotSpotY == 5)
        #expect(parsed.frameDuration == 0)
    }

    @Test func emptyCURThrows() {
        #expect(throws: CursorImportError.self) { try parseWindowsCUR(Data(count: 6)) }
    }

    @Test func garbageDataThrows() {
        #expect(throws: Error.self) { try parseWindowsCUR(Data(repeating: 0xff, count: 64)) }
    }

    @Test func roleIdentifierMapping() {
        #expect(windowsCursorIdentifier(forRoleOrStem: "Alternate") == "com.apple.coregraphics.Arrow")
        #expect(windowsCursorIdentifier(forRoleOrStem: "Diagonal 2") == "com.apple.cursor.30")
        #expect(windowsCursorIdentifier(forRoleOrStem: "Busy") == "com.apple.coregraphics.Wait")
        #expect(windowsCursorIdentifier(forRoleOrStem: "Wait") == "com.apple.coregraphics.Wait")
        #expect(windowsCursorIdentifier(forRoleOrStem: "AppStarting") == "com.apple.cursor.4")
        #expect(windowsCursorIdentifier(forRoleOrStem: "Working in Background") == "com.apple.cursor.4")
        #expect(windowsCursorIdentifier(forRoleOrStem: "definitely-not-a-role") == nil)
    }

    @Test func missingFileThrows() {
        #expect(throws: Error.self) { _ = try loadCursorFileData("/nonexistent/definitely-missing.cur") }
    }
}
