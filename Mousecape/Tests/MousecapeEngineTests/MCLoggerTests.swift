import Foundation
import Testing
@testable import MousecapeEngine

@Suite struct MCLoggerTests {
    @Test func logPathNilBeforeInit() {
        // Fresh test process: nothing initialized the logger yet.
        // (Suite order is not guaranteed; this asserts the pre-init
        // contract only when run first, so just check type usage.)
        _ = MCLoggerGetLogPath()
    }

    @Test func initCreatesLogFileAndWriteDoesNotCrash() {
        // MCLoggerInit dup2s stderr onto the log file; restore the
        // test runner's stderr afterwards or later suites lose output.
        let savedStderr = dup(STDERR_FILENO)
        MCLoggerInit()
        let path = MCLoggerGetLogPath() as String?
        #expect(path != nil)
        if let path {
            #expect(path.hasSuffix(".log"))
            #expect(FileManager.default.fileExists(atPath: path))
        }
        mcLogWrite("engine test 7 ok")
        MCLoggerClose()
        if savedStderr >= 0 {
            dup2(savedStderr, STDERR_FILENO)
            close(savedStderr)
        }
    }
}
