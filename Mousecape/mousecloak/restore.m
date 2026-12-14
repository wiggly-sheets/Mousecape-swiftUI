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
#import <AppKit/AppKit.h>
#import "CGSInternal/CGSCursor.h"

NSString *restoreStringForIdentifier(NSString *identifier) {
    NSString *prefix = @"com.sdmj76.mousecape.backup.";
    if ([identifier hasPrefix:prefix] && identifier.length > prefix.length) {
        return [identifier substringFromIndex:prefix.length];
    }
    return identifier;
}

// Pristine factory cursor images shipped in the app bundle
// (DefaultMacCape.cape, extracted system defaults). WindowServer
// registrations, core slots, NSCursor presets, and backups can all
// reflect a previously applied custom cape; disk resources cannot.
static NSDictionary *MCPristineCursors(void) {
    static NSDictionary *cursors = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        NSString *path = [[[NSProcessInfo processInfo] environment] objectForKey:@"MOUSECAPE_DEFAULT_CAPE"];
        if (!path) {
            path = [[NSBundle mainBundle] pathForResource:@"DefaultMacCape" ofType:@"cape"];
        }
        if (!path) {
            NSString *dir = [[NSBundle mainBundle] executablePath].stringByDeletingLastPathComponent;
            for (int i = 0; i < 6 && dir.length > 1; i++) {
                dir = dir.stringByDeletingLastPathComponent;
                NSString *candidate = [dir stringByAppendingPathComponent:@"Resources/DefaultMacCape.cape"];
                if ([[NSFileManager defaultManager] fileExistsAtPath:candidate]) {
                    path = candidate;
                    break;
                }
            }
        }
        if (path) {
            NSDictionary *capeDict = [NSDictionary dictionaryWithContentsOfFile:path];
            cursors = capeDict[@"Cursors"];
        }
    });
    return cursors;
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

    // 1) Pristine disk images (factory defaults shipped in the bundle)
    //    win over any WindowServer-side state, polluted or not.
    NSDictionary *pristineCursors = MCPristineCursors();
    NSDictionary *pristine = pristineCursors[restoreIdent];
    if (!pristine && [restoreIdent hasSuffix:@".ArrowS"]) {
        pristine = pristineCursors[@"com.apple.coregraphics.Arrow"];
    }
    if (!pristine && [restoreIdent hasSuffix:@".IBeamS"]) {
        pristine = pristineCursors[@"com.apple.coregraphics.IBeam"];
    }

    BOOL done = NO;
    if (pristine) {
        done = applyCapeForIdentifier(pristine, restoreIdent, YES, NO);
        MMLog("    Pristine restore: %s", restoreIdent.UTF8String);
    }
    if (!done && cape && registered) {
        BOOL success = applyCapeForIdentifier(cape, restoreIdent, YES, YES);
        MMLog("    Backup restore result: %s", success ? "SUCCESS" : "FAILED");
        done = success;
    }
    if (!done) {
        CGError removeErr = CGSRemoveRegisteredCursor(CGSMainConnectionID(), (char *)restoreIdent.UTF8String, true);
        if (removeErr == kCGErrorSuccess) {
            MMLog("    Removed override (built-in fallback): %s", restoreIdent.UTF8String);
        } else {
            MMLog("    Skipped - no pristine/backup image, remove err %d", (int)removeErr);
        }
    }

    CGSRemoveRegisteredCursor(CGSMainConnectionID(), (char *)ident.UTF8String, true);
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

    // Drop core-slot overrides; named cursors restore from disk below.
    CoreCursorUnregisterAll(CGSMainConnectionID());
    // Unconditional: helper must not reapply the old cape after reset.
    MCSetDefault(NULL, MCPreferencesAppliedCursorKey);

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
        for (CGSCursorID i = 0; i < 45; i++) {
            CoreCursorSet(CGSMainConnectionID(), i);
        }
        MCSetDefault(NULL, MCPreferencesAppliedCursorKey);

        MMLog(BOLD GREEN "Successfully restored all cursors." RESET);
    } else {
        MMLog(BOLD RED "Received an error while restoring core cursors." RESET);
    }

    // Restore original scale settings
    CGSSetCursorScale(CGSMainConnectionID(), originalScale);
    MCSetDefault(originalScalePref, MCPreferencesCursorScaleKey);

    MMLog("=== resetAllCursors complete ===");
}
