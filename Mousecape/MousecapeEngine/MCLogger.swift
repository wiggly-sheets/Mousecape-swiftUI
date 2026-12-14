import Foundation
#if canImport(AppKit)
import AppKit
#endif

// Swift port of MCLogger.m. The C entry points keep their exact names via
// @_cdecl so the clang headers in MousecapeEngineC remain the API contract
// for the Objective-C files not yet ported. In Release builds the header
// turns the C calls into no-op macros, so these exports are simply unused.

final class MCLoggerState: @unchecked Sendable {
    static let shared = MCLoggerState()
    let lock = NSLock()
    var logFile: UnsafeMutablePointer<FILE>?
    var logPath: String?
    var timestampFormatter: DateFormatter?
    var shutdownObserver: NSObjectProtocol?
}

let mcLogger = MCLoggerState.shared

func mcLogWrite(_ message: String) {
    mcLogger.lock.lock(); defer { mcLogger.lock.unlock() }
    print(message)
    if let logFile = mcLogger.logFile {
        let stamp = mcLogger.timestampFormatter?.string(from: Date()) ?? ""
        fputs("[\(stamp)] \(message)\n", logFile)
        fflush(logFile)
    }
}

/// Swift equivalent of the MMLog/MMOut macros: file logging in DEBUG,
/// stdout only in Release (matching MCDefs.h).
func mcLog(_ message: String) {
    #if DEBUG
    mcLogWrite(message)
    #else
    print(message)
    #endif
}

@_cdecl("MCMousecapeLogCString")
public func mcLoggerLogCString(_ message: UnsafePointer<CChar>) {
    mcLogWrite(String(cString: message))
}

@_cdecl("MCLoggerGetLogPath")
public func mcLoggerGetLogPathImpl() -> NSString? {
    mcLogger.logPath as NSString?
}

@_cdecl("MCLoggerInit")
public func mcLoggerInitImpl() {
    #if DEBUG
    if mcLogger.timestampFormatter == nil {
        let f = DateFormatter(); f.dateFormat = "HH:mm:ss.SSS"
        mcLogger.timestampFormatter = f
    }
    let logsDir = ("~/Library/Logs/Mousecape" as NSString).expandingTildeInPath
    try? FileManager.default.createDirectory(atPath: logsDir, withIntermediateDirectories: true)
    mcLoggerCleanOldLogs(logsDir)
    let fileFormatter = DateFormatter(); fileFormatter.dateFormat = "yyyy-MM-dd_HH-mm-ss"
    let path = (logsDir as NSString).appendingPathComponent("mousecloak_\(fileFormatter.string(from: Date())).log")
    mcLogger.logPath = path
    if let fp = fopen(path, "a") {
        mcLogger.logFile = fp
        dup2(fileno(fp), STDERR_FILENO)
        let ver = ProcessInfo.processInfo.operatingSystemVersion
        mcLogWrite("=== Mousecape Debug Log ===")
        mcLogWrite("Time: \(Date())")
        mcLogWrite("macOS: \(ver.majorVersion).\(ver.minorVersion).\(ver.patchVersion)")
        mcLogWrite("User: \(NSUserName())")
        mcLogWrite("Home: \(NSHomeDirectory())")
        mcLogWrite("Process: \(ProcessInfo.processInfo.processName) (PID: \(ProcessInfo.processInfo.processIdentifier))")
        mcLogWrite("Log file: \(path)")
        mcLogWrite("--- User Preferences ---")
        let domain = "com.sdmj76.Mousecape" as CFString
        if let v = CFPreferencesCopyValue("MCAppliedCursor" as CFString, domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost) {
            mcLogWrite("  MCAppliedCursor: \(v)")
        } else { mcLogWrite("  MCAppliedCursor: (not set)") }
        if let v = CFPreferencesCopyValue("MCCursorScale" as CFString, domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost) {
            if let num = v as? NSNumber {
                mcLogWrite("  MCCursorScale: \(String(format: "%.2f", num.doubleValue))")
            }
        } else { mcLogWrite("  MCCursorScale: (not set)") }
        mcLogWrite("=============================")
        mcLoggerRegisterForShutdown()
    }
    #endif
}

@_cdecl("MCLoggerClose")
public func mcLoggerCloseImpl() {
    if let fp = mcLogger.logFile {
        mcLogWrite("=== Log End ===")
        fflush(fp); fclose(fp); mcLogger.logFile = nil
    }
    if let obs = mcLogger.shutdownObserver {
        NotificationCenter.default.removeObserver(obs)
        mcLogger.shutdownObserver = nil
    }
}

func mcLoggerCleanOldLogs(_ logsDir: String) {
    guard let files = try? FileManager.default.contentsOfDirectory(atPath: logsDir) else { return }
    let cutoff = Date().addingTimeInterval(-24 * 60 * 60)
    for name in files where name.hasSuffix(".log") {
        let full = (logsDir as NSString).appendingPathComponent(name)
        if let attrs = try? FileManager.default.attributesOfItem(atPath: full),
           let mod = attrs[.modificationDate] as? Date, mod < cutoff {
            try? FileManager.default.removeItem(atPath: full)
        }
    }
}

func mcLoggerRegisterForShutdown() {
    #if canImport(AppKit)
    mcLogger.shutdownObserver = NSWorkspace.shared.notificationCenter.addObserver(
        forName: NSWorkspace.willPowerOffNotification, object: nil, queue: .main) { _ in
        mcLogWrite("=== System Shutdown/Logout Detected ===")
        mcLoggerCloseImpl()
    }
    #endif
}
