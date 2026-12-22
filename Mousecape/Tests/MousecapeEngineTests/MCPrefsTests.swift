import Foundation
import Testing
@testable import MousecapeEngine

// Serialized: every test round-trips through one cfprefsd key.
@Suite(.serialized) struct MCPrefsTests {
    private let key = "MCTestMKProbe"

    private func set(_ value: AnyObject?) {
        MCSetDefaultFor(value, key, (kCFPreferencesCurrentUser as NSString) as String, (kCFPreferencesAnyHost as NSString) as String)
    }
    private func get() -> AnyObject? {
        MCDefault(key) as AnyObject?
    }
    private func eventually(_ probe: () -> Bool) -> Bool {
        for _ in 0..<40 { if probe() { return true }; Thread.sleep(forTimeInterval: 0.05) }
        return probe()
    }

    @Test func missingKeyReturnsNil() {
        set(nil)
        #expect(eventually { get() == nil })
    }

    @Test func stringRoundTrip() {
        set("hello" as NSString)
        defer { set(nil) }
        #expect(eventually { (get() as? String) == "hello" })
    }

    @Test func numberRoundTrip() {
        set(NSNumber(value: 42))
        defer { set(nil) }
        #expect(eventually { (get() as? NSNumber)?.intValue == 42 })
    }

    @Test func setNilRemovesKey() {
        set("x" as NSString)
        _ = eventually { (get() as? String) == "x" }
        set(nil)
        #expect(eventually { get() == nil })
    }

    @Test func keyConstantsHaveExpectedValues() {
        #expect(MCPreferencesAppliedCursorKey == "MCAppliedCursor")
        #expect(MCPreferencesCursorScaleKey == "MCCursorScale")
        #expect(MCPreferencesHandednessKey == "MCHandedness")
        #expect(MCPreferencesLightCursorKey == "MCLightCursor")
        #expect(MCPreferencesDarkCursorKey == "MCDarkCursor")
        #expect(MCPreferencesAppearanceCursorsEnabledKey == "MCAppearanceCursorsEnabled")
        #expect(MCPreferencesBaseCursorKey == "MCBaseCursor")
        #expect(MCPreferencesCursorShadowKey == "MCCursorShadow")
        #expect(MCPreferencesPadCursorCanvasKey == "MCPadCursorCanvas")
    }

    @Test func padCanvasOverride() {
        let user = (kCFPreferencesCurrentUser as NSString) as String
        let host = (kCFPreferencesAnyHost as NSString) as String
        defer { MCSetDefaultFor(nil, MCPreferencesPadCursorCanvasKey, user, host) }

        MCSetDefaultFor(NSNumber(value: true), MCPreferencesPadCursorCanvasKey, user, host)
        #expect(eventually { mcShouldPadCursorCanvasImpl() == true })
        MCSetDefaultFor(NSNumber(value: false), MCPreferencesPadCursorCanvasKey, user, host)
        #expect(eventually { mcShouldPadCursorCanvasImpl() == false })
    }

    @Test func longAnimationDetection() throws {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("MousecapeTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }

        func writeCape(_ name: String, frameCount: Int?) throws -> String {
            var arrow: [String: Any] = [:]
            if let frameCount { arrow["FrameCount"] = frameCount }
            let cape: [String: Any] = ["Cursors": ["com.apple.coregraphics.Arrow": arrow]]
            let url = dir.appendingPathComponent(name)
            let data = try PropertyListSerialization.data(fromPropertyList: cape, format: .binary, options: 0)
            try data.write(to: url)
            return url.path
        }

        let long = try writeCape("long.cape", frameCount: 25)
        let short = try writeCape("short.cape", frameCount: 24)
        #expect(mcCapeContainsLongAnimationAtPathImpl(long as NSString))
        #expect(!mcCapeContainsLongAnimationAtPathImpl(short as NSString))
        #expect(!mcCapeContainsLongAnimationAtPathImpl((dir.path + "/missing.cape") as NSString))
    }
}
