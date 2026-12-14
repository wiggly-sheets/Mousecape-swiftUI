//
//  restore.m
//  Mousecape
//
//  Created by Alex Zielenski on 2/1/14.
//  Copyright (c) 2014 Alex Zielenski. All rights reserved.
//

#import "backup.h"
#import "apply.h"
#import "MCPrefs.h"
#import "MCDefs.h"
#import "CGSInternal/CGSCursor.h"

NSString *restoreStringForIdentifier(NSString *identifier) {
    NSString *prefix = @"com.sdmj76.mousecape.backup.";
    if ([identifier hasPrefix:prefix] && identifier.length > prefix.length) {
        return [identifier substringFromIndex:prefix.length];
    }
    return identifier;
}

// System core cursor index for a named cursor (e.g. Arrow -> 0), from
// CGSCursorNameForSystemCursor. Core images are the true built-in defaults;
// a backup captured after a custom cape was applied contains that cape, so
// restoring from backup perpetuates it. Prefer core images when available.
static NSNumber *MCCoreCursorIDForName(NSString *name) {
    static NSDictionary *coreIDByName = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        NSMutableDictionary *map = [NSMutableDictionary dictionary];
        for (int i = 0; i < 128; i++) {
            char *cname = CGSCursorNameForSystemCursor((CGSCursorID)i);
            if (cname) {
                map[[NSString stringWithUTF8String:cname]] = @(i);
            }
        }
        coreIDByName = map;
    });
    return coreIDByName[name];
}

void restoreCursorForIdentifier(NSString *ident) {
    MMLog("  Restoring: %s", ident.UTF8String);
    bool registered = false;
    MCIsCursorRegistered(CGSMainConnectionID(), (char *)ident.UTF8String, &registered);

    NSString *restoreIdent = restoreStringForIdentifier(ident);
    NSDictionary *cape = capeWithIdentifier(ident);

    MMLog("    Restore target: %s, registered: %s, cape: %s",
          restoreIdent.UTF8String,
          registered ? "YES" : "NO",
          cape ? "YES" : "NO");

    NSNumber *coreID = MCCoreCursorIDForName(restoreIdent);
    if (coreID) {
        CFArrayRef images = NULL;
        CGSize size;
        CGPoint hotSpot;
        NSUInteger frameCount;
        CGFloat frameDuration;
        CGError err = CoreCursorCopyImages(CGSMainConnectionID(), (CGSCursorID)coreID.intValue, &images, &size, &hotSpot, &frameCount, &frameDuration);
        if (err == kCGErrorSuccess && images && CFArrayGetCount(images) > 0) {
            int seed = 0;
            err = CGSRegisterCursorWithImages(CGSMainConnectionID(), (char *)restoreIdent.UTF8String, true, true, size, hotSpot, frameCount, frameDuration, images, &seed);
            CFRelease(images);
            MMLog("    Core restore (id %ld): %s", (long)coreID.intValue, err == kCGErrorSuccess ? "SUCCESS" : "FAILED");
            if (err != kCGErrorSuccess && cape && registered) {
                BOOL success = applyCapeForIdentifier(cape, restoreIdent, YES, YES);
                MMLog("    Backup fallback result: %s", success ? "SUCCESS" : "FAILED");
            }
        }
    } else if (cape && registered) {
        BOOL success = applyCapeForIdentifier(cape, restoreIdent, YES, YES);
        MMLog("    Restore result: %s", success ? "SUCCESS" : "FAILED");
    } else {
        MMLog("    Skipped - no cape or not registered");
    }

    CGSRemoveRegisteredCursor(CGSMainConnectionID(), (char *)ident.UTF8String, false);
    MMLog("    Removed backup cursor");
}

void resetAllCursors(void) {
    MMLog("=== resetAllCursors ===");

    // Save current scale settings
    float originalScale;
    CGSGetCursorScale(CGSMainConnectionID(), &originalScale);
    id originalScalePref = MCDefault(MCPreferencesCursorScaleKey);

    // Temporarily set scale to 1.0 to ensure system cursors are restored
    // at their original size, not scaled by the current preference
    MCSetDefault(@1.0, MCPreferencesCursorScaleKey);
    CGSSetCursorScale(CGSMainConnectionID(), 1.0);

    // Restore all cursors (default + synonyms)
    MMLog("--- Restoring all cursors ---");
    MCEnumerateAllCursorIdentifiers(^(NSString *name) {
        restoreCursorForIdentifier(backupStringForIdentifier(name));
    });

    // Restore auxiliary/core cursors
    MMLog("--- Restoring core cursors ---");
    CGError err = CoreCursorUnregisterAll(CGSMainConnectionID());
    MMLog("CoreCursorUnregisterAll result: %d", err);

    if (err == 0) {
        MCSetDefault(NULL, MCPreferencesAppliedCursorKey);

        for (int x = 0; x < 45; x++) {
            CoreCursorSet(CGSMainConnectionID(), x);
        }

        MMLog(BOLD GREEN "Successfully restored all cursors." RESET);
    } else {
        MMLog(BOLD RED "Received an error while restoring core cursors." RESET);
    }

    // Restore original scale settings
    CGSSetCursorScale(CGSMainConnectionID(), originalScale);
    MCSetDefault(originalScalePref, MCPreferencesCursorScaleKey);

    MMLog("=== resetAllCursors complete ===");
}
