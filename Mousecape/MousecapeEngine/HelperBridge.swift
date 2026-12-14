import Foundation
import MousecapeEngineC

private enum MCPrefsBuffer {
    static var storage = [CChar](repeating: 0, count: 4096)
}

@_cdecl("MCPrefsGetLastAppliedCapePath")
public func mcPrefsGetLastAppliedCapePathImpl() -> UnsafePointer<CChar>? {
    guard let value = mcDefaultImpl(MCPreferencesAppliedCursorKey as NSString) as? String else { return nil }
    let bytes = Array(value.utf8CString)
    MCPrefsBuffer.storage.withUnsafeMutableBufferPointer { buffer in
        let count = min(bytes.count, buffer.count - 1)
        for idx in 0..<count {
            buffer[idx] = bytes[idx]
        }
        if count < buffer.count {
            buffer[count] = 0
        }
    }
    return MCPrefsBuffer.storage.withUnsafeBufferPointer { $0.baseAddress }
}

@_cdecl("MCSetPreferenceValue")
public func mcSetPreferenceValueImpl(_ value: AnyObject?, _ key: NSString) {
    mcSetDefaultForImpl(value, key, NSString(string: kCFPreferencesCurrentUser), NSString(string: kCFPreferencesAnyHost))
}

@_cdecl("ResetCursorsToDefault")
public func resetCursorsToDefaultImpl() {
    resetAllCursorsImpl()
}

@_cdecl("HelperLog")
public func helperLogImpl(_ message: UnsafePointer<CChar>?) {
    guard let message else { return }
    mcLogWrite(String(cString: message))
}