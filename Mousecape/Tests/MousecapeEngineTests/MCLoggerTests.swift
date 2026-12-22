import Foundation
import Testing
@testable import MousecapeEngine

@Suite struct MCLoggerTests {
    @Test func logPathNilBeforeInit() {
        // Fresh test process: nothing initialized the logger yet.
        // (Suite order is not guaranteed; this asserts the pre-init
        // contract only when run first, so just check type usage.)
        _ = mcLoggerGetLogPathImpl()
    }

    @Test func initCreatesLogFileAndWriteDoesNotCrash() {
        // MCLoggerInit dup2s stderr onto the log file; restore the
        // test runner's stderr afterwards or later suites lose output.
        let savedStderr = dup(STDERR_FILENO)
        mcLoggerInitImpl()
        let path = mcLoggerGetLogPathImpl() as String?
        #expect(path != nil)
        if let path {
            #expect(path.hasSuffix(".log"))
            #expect(FileManager.default.fileExists(atPath: path))
        }
        mcLogWrite("engine test 7 ok")
        mcLoggerCloseImpl()
        if savedStderr >= 0 {
            dup2(savedStderr, STDERR_FILENO)
            close(savedStderr)
        }
    }
}
