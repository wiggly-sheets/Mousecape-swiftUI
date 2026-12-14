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
    }
}
