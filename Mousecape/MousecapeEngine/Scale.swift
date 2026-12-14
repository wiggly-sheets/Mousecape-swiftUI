import Foundation
import MousecapeCGS

// Swift port of scale.m (cursor scale through CGS + accessibility prefs).

@_cdecl("cursorScale")
public func cursorScaleImpl() -> Float {
    var value: Float = 0
    CGSGetCursorScale(CGSMainConnectionID(), &value)
    return value
}

@_cdecl("defaultCursorScale")
public func defaultCursorScaleImpl() -> Float {
    let raw = mcDefaultImpl(MCPreferencesCursorScaleKey as NSString)
    var scale: Float = (raw as? NSNumber)?.floatValue ?? 1
    // Valid range is [0.5, 16]; CGS resets scales below 0.5 to 1.0.
    if !scale.isFinite || scale <= 0 || scale > 16 { scale = 1 }
    else if scale < 0.5 { scale = 0.5 }
    return scale
}

@_cdecl("setCursorScale")
public func setCursorScaleImpl(_ dblIn: Float) -> Bool {
    var dbl = dblIn
    let esc = "\u{1b}"
    if !dbl.isFinite || dbl <= 0 || dbl > 16 {
        mcLog("\(esc)[1m\(esc)[31mInvalid cursor scale (must be 0 < scale <= 16)\(esc)[0m")
        return false
    }
    if dbl < 0.5 { dbl = 0.5 } // CGS resets sub-0.5 scales to 1.0
    var cgsSuccess = false
    var prefSuccess = false
    let err = CGSSetCursorScale(CGSMainConnectionID(), dbl)
    if err.rawValue == 0 {
        mcLog("\(esc)[1m\(esc)[32mCGSSetCursorScale succeeded (\(dbl)x)\(esc)[0m")
        cgsSuccess = true
    } else {
        mcLog("\(esc)[1m\(esc)[33mCGSSetCursorScale failed (error \(err.rawValue))\(esc)[0m")
    }
    if dbl >= 1.0 {
        CFPreferencesSetAppValue("mouseDriverCursorSize" as CFString, NSNumber(value: dbl) as CFNumber, "com.apple.universalaccess" as CFString)
        if CFPreferencesAppSynchronize("com.apple.universalaccess" as CFString) {
            mcLog("System preference updated to \(dbl)x")
            prefSuccess = true
            CFNotificationCenterPostNotification(CFNotificationCenterGetDistributedCenter(),
                CFNotificationName("com.apple.accessibility.cache.cursor.size" as CFString), nil, nil, true)
        } else {
            mcLog("\(esc)[1m\(esc)[33mFailed to sync accessibility preferences\(esc)[0m")
        }
    } else {
        mcLog("System preference not updated (scale < 1.0, shrinking not supported)")
    }
    if cgsSuccess || prefSuccess {
        mcLog("\(esc)[1m\(esc)[32mCursor scale set to \(dbl)x\(esc)[0m")
        return true
    }
    mcLog("\(esc)[1m\(esc)[31mFailed to set cursor scale!\(esc)[0m")
    return false
}
