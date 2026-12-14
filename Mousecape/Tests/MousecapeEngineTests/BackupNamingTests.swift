import Foundation
import Testing
@testable import MousecapeEngine

@Suite struct BackupNamingTests {
    @Test func backupStringPrefixesIdentifier() {
        #expect(backupStringForIdentifier("com.apple.coregraphics.Arrow") == "com.sdmj76.mousecape.backup.com.apple.coregraphics.Arrow")
    }

    @Test func restoreStringStripsPrefix() {
        #expect(restoreStringForIdentifier("com.sdmj76.mousecape.backup.com.apple.coregraphics.Arrow") == "com.apple.coregraphics.Arrow")
    }

    @Test func roundTrip() {
        for id in ["com.apple.coregraphics.IBeam", "com.apple.cursor.23", "x"] {
            #expect(restoreStringForIdentifier(backupStringForIdentifier(id)) == id)
        }
    }

    @Test func nonPrefixedIdentifierUnchanged() {
        #expect(restoreStringForIdentifier("com.apple.coregraphics.Wait") == "com.apple.coregraphics.Wait")
    }

    @Test func barePrefixUnchanged() {
        // length > prefix.length guard: exact prefix stays as-is
        #expect(restoreStringForIdentifier("com.sdmj76.mousecape.backup.") == "com.sdmj76.mousecape.backup.")
    }
}
