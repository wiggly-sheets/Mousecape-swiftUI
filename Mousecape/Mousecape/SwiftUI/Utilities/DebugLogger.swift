import Foundation

enum DebugLogger {
    static func log(_ message: String) {
        debugPrint("[Mousecape] \(message)")
    }
}
