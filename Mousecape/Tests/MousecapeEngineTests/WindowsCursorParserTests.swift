import Foundation
import Testing
@testable import MousecapeEngine

@Suite struct WindowsCursorParserTests {
    private func writeTempCUR() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("engine-test-\(UUID().uuidString).cur")
        try makeCUR(png: onePixelPNG, hotX: 3, hotY: 5).write(to: url)
        return url
    }

    @Test func parsesTempCURFile() throws {
        let url = try writeTempCUR()
        defer { try? FileManager.default.removeItem(at: url) }
        let result = try WindowsCursorParser.parse(fileURL: url)
        #expect(result.frameCount == 1)
        #expect(result.width == 1)
        #expect(result.height == 1)
        #expect(result.hotSpotX == 3)
        #expect(result.hotSpotY == 5)
    }

    @Test func missingFileThrows() {
        let url = URL(fileURLWithPath: "/nonexistent/missing.cur")
        #expect(throws: Error.self) { _ = try WindowsCursorParser.parse(fileURL: url) }
    }
}
