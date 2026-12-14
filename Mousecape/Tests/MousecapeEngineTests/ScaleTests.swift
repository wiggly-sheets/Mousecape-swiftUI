import Foundation
import Testing
@testable import MousecapeEngine

// defaultCursorScale reads a process-wide preference, so run serialized.
@Suite(.serialized) final class ScaleTests {
    private var saved: AnyObject?

    private func install(_ value: AnyObject?) {
        if saved == nil { saved = MCDefault(MCPreferencesCursorScaleKey) as AnyObject? }
        MCSetDefaultFor(value, MCPreferencesCursorScaleKey,
                        (kCFPreferencesCurrentUser as NSString) as String,
                        (kCFPreferencesAnyHost as NSString) as String)
    }
    private func restore() {
        MCSetDefaultFor(saved, MCPreferencesCursorScaleKey,
                        (kCFPreferencesCurrentUser as NSString) as String,
                        (kCFPreferencesAnyHost as NSString) as String)
        saved = nil
    }

    @Test func missingPrefDefaultsToOne() {
        install(nil); defer { restore() }
        #expect(defaultCursorScale() == 1)
    }

    @Test func validValuesPassThrough() {
        install(NSNumber(value: 2.5)); defer { restore() }
        #expect(defaultCursorScale() == 2.5)
        install(NSNumber(value: 0.75))
        #expect(defaultCursorScale() == 0.75)
    }

    @Test func belowMinimumClampsToHalf() {
        install(NSNumber(value: 0.3)); defer { restore() }
        #expect(defaultCursorScale() == 0.5)
    }

    @Test func invalidValuesDefaultToOne() {
        for bad in [NSNumber(value: 99), NSNumber(value: -2), NSNumber(value: 0)] {
            install(bad)
            #expect(defaultCursorScale() == 1)
        }
        install("not-a-number" as NSString); defer { restore() }
        #expect(defaultCursorScale() == 1)
    }

    // Invalid inputs must be rejected before any CGS call touches system state.
    @Test func setRejectsInvalid() {
        #expect(setCursorScale(0) == false)
        #expect(setCursorScale(-1) == false)
        #expect(setCursorScale(17) == false)
        #expect(setCursorScale(.nan) == false)
        #expect(setCursorScale(.infinity) == false)
    }
}