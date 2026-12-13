//
//  scale.m
//  Mousecape
//
//  Created by Alex Zielenski on 2/2/14.
//  Copyright (c) 2014 Alex Zielenski. All rights reserved.
//

#import "scale.h"
#import "MCPrefs.h"
#import "MCDefs.h"
#import "CGSCursor.h"
#import <math.h>
#import <Foundation/Foundation.h>

float cursorScale(void) {
    float value;
    CGSGetCursorScale(CGSMainConnectionID(), &value);
    return value;
}

float defaultCursorScale(void) {
    id rawValue = MCDefault(MCPreferencesCursorScaleKey);
    float scale = [rawValue isKindOfClass:[NSNumber class]] ? [rawValue floatValue] : 1;
    // Valid range is [0.5, 16]; CGS resets scales below 0.5 to 1.0.
    if (!isfinite(scale) || scale <= 0 || scale > 16)
        scale = 1;
    else if (scale < 0.5f)
        scale = 0.5f;
    return scale;
}

BOOL setCursorScale(float dbl) {
    if (!isfinite(dbl) || dbl <= 0 || dbl > 16) {
        MMLog(BOLD RED "Invalid cursor scale (must be 0 < scale <= 16)" RESET);
        return NO;
    }

    if (dbl < 0.5f) dbl = 0.5f; // CGS resets sub-0.5 scales to 1.0

    BOOL cgsSuccess = NO;
    BOOL prefSuccess = NO;

    // Method 1: Use CGS API (immediate effect)
    CGError err = CGSSetCursorScale(CGSMainConnectionID(), dbl);
    if (err == noErr) {
        MMLog(GREEN "CGSSetCursorScale succeeded (%.1fx)" RESET, dbl);
        cgsSuccess = YES;
    } else {
        MMLog(YELLOW "CGSSetCursorScale failed (error %d)" RESET, err);
    }

    // Method 2: Update system preference (for persistence and system settings UI sync)
    // System settings only support scale >= 1.0 (magnification only, no shrinking)
    if (dbl >= 1.0) {
        CFPreferencesSetAppValue(CFSTR("mouseDriverCursorSize"),
                                 (__bridge CFNumberRef)@(dbl),
                                 CFSTR("com.apple.universalaccess"));

        if (CFPreferencesAppSynchronize(CFSTR("com.apple.universalaccess"))) {
            MMLog("System preference updated to %.1fx", dbl);
            prefSuccess = YES;

            // Notify system of preference change
            CFNotificationCenterPostNotification(
                CFNotificationCenterGetDistributedCenter(),
                CFSTR("com.apple.accessibility.cache.cursor.size"),
                NULL, NULL, true);
        } else {
            MMLog(YELLOW "Failed to sync accessibility preferences" RESET);
        }
    } else {
        MMLog("System preference not updated (scale < 1.0, shrinking not supported)");
    }

    // Success if either method worked
    if (cgsSuccess || prefSuccess) {
        MMLog(GREEN "Cursor scale set to %.1fx" RESET, dbl);
        return YES;
    } else {
        MMLog(RED "Failed to set cursor scale!" RESET);
        return NO;
    }
}
