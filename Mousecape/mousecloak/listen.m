//
//  listen.m
//  Mousecape
//
//  Created by Alex Zielenski on 2/1/14.
//  Copyright (c) 2014 Alex Zielenski. All rights reserved.
//

#import "listen.h"
#import "apply.h"
#import <SystemConfiguration/SystemConfiguration.h>
#import "MCPrefs.h"
#import "MCDefs.h"
#import "CGSCursor.h"
#import <Cocoa/Cocoa.h>
#import "scale.h"

// Returns the cape identifier that should be applied right now.
// When per-appearance cursors are enabled, the identifier configured for the
// current system appearance (light/dark) wins; otherwise (or when that slot
// is empty) the regular applied cursor is used.
static NSString *MCStringPref(NSString *key) {
    id value = MCDefault(key);
    return [value isKindOfClass:[NSString class]] ? value : nil;
}

static BOOL MCIsUsableIdentifier(NSString *ident) {
    return ident.length > 0 && ![ident containsString:@"/"] && ![ident containsString:@".."];
}

static BOOL MCCapeFileExists(NSString *ident) {
    NSString *home = NSHomeDirectoryForUser(NSUserName());
    if (!home) return NO;
    NSString *capesDir = [home stringByAppendingPathComponent:@"Library/Application Support/Mousecape/capes"];
    NSString *path = [[capesDir stringByAppendingPathComponent:ident] stringByAppendingPathExtension:@"cape"];
    return [[NSFileManager defaultManager] fileExistsAtPath:path];
}

static NSString *MCPreferredAppliedIdentifier(void) {
    NSString *ident = MCStringPref(MCPreferencesAppliedCursorKey);
    if (!MCIsUsableIdentifier(ident)) ident = nil;
    if (MCFlag(MCPreferencesAppearanceCursorsEnabledKey)) {
        NSString *style = (__bridge_transfer NSString *)CFPreferencesCopyValue(
            CFSTR("AppleInterfaceStyle"), kCFPreferencesAnyApplication,
            kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        NSString *slot = MCStringPref([style isEqualToString:@"Dark"] ? MCPreferencesDarkCursorKey : MCPreferencesLightCursorKey);
        if (MCIsUsableIdentifier(slot) && MCCapeFileExists(slot)) {
            ident = slot;
        } else {
            NSString *base = MCStringPref(MCPreferencesBaseCursorKey);
            if (MCIsUsableIdentifier(base) && MCCapeFileExists(base)) ident = base;
        }
    }
    return ident;
}

static void reapplyCurrentUserCape(void) {
    static NSString *lastReappliedPath = nil;
    NSString *capePath = appliedCapePathForUser(NSUserName());
    MMLog("Appearance/preferences changed; cape path: %s", capePath ? capePath.UTF8String : "(none)");
    if (capePath && ![capePath isEqualToString:lastReappliedPath]) {
        // Guard against our own apply writing MCAppliedCursor and re-posting
        // the Darwin notification back into this observer.
        lastReappliedPath = [capePath copy];
        BOOL success = applyCapeAtPathReapply(capePath);
        MMLog("Reapply result: %s", success ? "SUCCESS" : "FAILED");
    }
    setCursorScale(defaultCursorScale());
}

static void MCPrefsChangedCallback(CFNotificationCenterRef center, void *observer,
                                   CFStringRef name, const void *object, CFDictionaryRef userInfo) {
    reapplyCurrentUserCape();
}

static void observeAppearanceAndPreferences(void) {
    static BOOL installed = NO;
    if (installed) return;
    installed = YES;
    // Reapply when the user switches between light and dark appearance.
    [[NSDistributedNotificationCenter defaultCenter] addObserverForName:@"AppleInterfaceThemeChangedNotification"
                                                             object:nil
                                                              queue:[NSOperationQueue mainQueue]
                                                         usingBlock:^(NSNotification *note) {
        reapplyCurrentUserCape();
    }];
    // Reapply when the light/dark cursor preferences change.
    CFNotificationCenterAddObserver(CFNotificationCenterGetDarwinNotifyCenter(),
                                    NULL,
                                    MCPrefsChangedCallback,
                                    CFSTR("com.sdmj76.Mousecape.preferencesChanged"),
                                    NULL,
                                    CFNotificationSuspensionBehaviorDeliverImmediately);
}

NSString *appliedCapePathForUser(NSString *user) {
    // Validate user - must not be empty or contain path separators
    if (!user || user.length == 0 || [user containsString:@"/"] || [user containsString:@".."]) {
        MMLog(BOLD RED "Invalid username" RESET);
        return nil;
    }

    NSString *home = NSHomeDirectoryForUser(user);
    if (!home) {
        MMLog(BOLD RED "Could not get home directory for user" RESET);
        return nil;
    }

    NSString *ident = MCPreferredAppliedIdentifier();

    // Validate identifier - remove any path traversal attempts
    if (ident && ([ident containsString:@"/"] || [ident containsString:@".."])) {
        MMLog(BOLD RED "Invalid cape identifier" RESET);
        return nil;
    }

    if (!ident || ident.length == 0) {
        return nil;
    }

    NSString *appSupport = [home stringByAppendingPathComponent:@"Library/Application Support"];
    NSString *capePath = [[[appSupport stringByAppendingPathComponent:@"Mousecape/capes"] stringByAppendingPathComponent:ident] stringByAppendingPathExtension:@"cape"];

    // Ensure the final path is within the expected directory
    NSString *standardPath = [capePath stringByStandardizingPath];
    NSString *expectedPrefix = [[appSupport stringByAppendingPathComponent:@"Mousecape/capes"] stringByStandardizingPath];
    if (![standardPath hasPrefix:expectedPrefix]) {
        MMLog(BOLD RED "Path traversal detected" RESET);
        return nil;
    }

    return capePath;
}

static void UserSpaceChanged(SCDynamicStoreRef	store, CFArrayRef changedKeys, void *info) {
    MMLog("========================================");
    MMLog("=== USER SPACE CHANGED EVENT ===");
    MMLog("========================================");

    CFStringRef currentConsoleUser = SCDynamicStoreCopyConsoleUser(store, NULL, NULL);

    MMLog("Console user: %s", currentConsoleUser ? [(__bridge NSString *)currentConsoleUser UTF8String] : "(null)");
    MMLog("Changed keys count: %ld", CFArrayGetCount(changedKeys));

    if (!currentConsoleUser || CFEqual(currentConsoleUser, CFSTR("loginwindow"))) {
        MMLog("Skipping - loginwindow or no user");
        if (currentConsoleUser) CFRelease(currentConsoleUser);
        return;
    }

    NSString *appliedPath = appliedCapePathForUser((__bridge NSString *)currentConsoleUser);
    MMLog(BOLD GREEN "User Space Changed to %s, applying cape..." RESET, [(__bridge NSString *)currentConsoleUser UTF8String]);
    MMLog("Cape path: %s", appliedPath ? appliedPath.UTF8String : "(none)");

    // Only attempt to apply if there's a valid cape path
    if (appliedPath) {
        BOOL success = applyCapeAtPathReapply(appliedPath);
        MMLog("Apply result: %s", success ? "SUCCESS" : "FAILED");
        if (!success) {
            MMLog(BOLD RED "Application of cape failed" RESET);
        }
    } else {
        MMLog("No cape configured for user");
    }

    setCursorScale(defaultCursorScale());
    MMLog("Cursor scale applied");

    CFRelease(currentConsoleUser);
}

void reconfigurationCallback(CGDirectDisplayID display,
    	CGDisplayChangeSummaryFlags flags,
    	void *userInfo) {
    MMLog("========================================");
    MMLog("=== DISPLAY RECONFIGURATION EVENT ===");
    MMLog("========================================");
    MMLog("Display ID: %u", display);
    MMLog("Flags: 0x%x", flags);
    MMLog("  kCGDisplayBeginConfigurationFlag: %s", (flags & kCGDisplayBeginConfigurationFlag) ? "YES" : "NO");
    MMLog("  kCGDisplaySetMainFlag: %s", (flags & kCGDisplaySetMainFlag) ? "YES" : "NO");
    MMLog("  kCGDisplayAddFlag: %s", (flags & kCGDisplayAddFlag) ? "YES" : "NO");
    MMLog("  kCGDisplayRemoveFlag: %s", (flags & kCGDisplayRemoveFlag) ? "YES" : "NO");

    NSString *capePath = appliedCapePathForUser(NSUserName());
    MMLog("Cape path: %s", capePath ? capePath.UTF8String : "(none)");
    if (capePath) {
        BOOL success = applyCapeAtPathReapply(capePath);
        MMLog("Apply result: %s", success ? "SUCCESS" : "FAILED");
    }

    // Re-apply the saved cursor scale from preferences.
    // On macOS 27 beta, display reconfiguration can reset the system cursor
    // scale to 1.0, so we must restore from the user's saved preference rather
    // than reading the (already-reset) current value from the system.
    float savedScale = defaultCursorScale();
    float currentScale = 0;
    CGSGetCursorScale(CGSMainConnectionID(), &currentScale);
    MMLog("Cursor scale after display change: %.2f (saved: %.2f)", currentScale, savedScale);
    // Force a re-apply even if values match — some macOS versions ignore
    // a "same-value" set and need a nudge to actually take effect.
    CGSSetCursorScale(CGSMainConnectionID(), savedScale + .3f);
    setCursorScale(savedScale);
    MMLog("Cursor scale restored to %.2f", savedScale);
}


void listener(void) {
#ifdef DEBUG
    MCLoggerInit();
#endif

    MMLog("========================================");
    MMLog("=== MOUSECAPE HELPER DAEMON STARTED ===");
    MMLog("========================================");

    NSOperatingSystemVersion ver = [[NSProcessInfo processInfo] operatingSystemVersion];
    MMLog("macOS version: %ld.%ld.%ld",
          (long)ver.majorVersion, (long)ver.minorVersion, (long)ver.patchVersion);
    MMLog("Process: %s (PID: %d)",
          [[[NSProcessInfo processInfo] processName] UTF8String],
          [[NSProcessInfo processInfo] processIdentifier]);
    MMLog("User: %s", NSUserName().UTF8String);
    MMLog("Home: %s", NSHomeDirectory().UTF8String);

    // Log environment variables
    MMLog("--- Environment Variables ---");
    NSDictionary *env = [[NSProcessInfo processInfo] environment];
    for (NSString *key in @[@"USER", @"HOME", @"DISPLAY", @"XPC_SERVICE_NAME"]) {
        MMLog("  %s = %s", key.UTF8String, [env[key] UTF8String] ?: "(null)");
    }

    SCDynamicStoreRef store = SCDynamicStoreCreate(NULL, CFSTR("com.apple.dts.ConsoleUser"), UserSpaceChanged, NULL);
    assert(store != NULL);

    CFStringRef key = SCDynamicStoreKeyCreateConsoleUser(NULL);
    assert(key != NULL);

    CFArrayRef keys = CFArrayCreate(NULL, (const void **)&key, 1, &kCFTypeArrayCallBacks);
    assert(keys != NULL);

    Boolean success = SCDynamicStoreSetNotificationKeys(store, keys, NULL);
    assert(success);

    NSApplicationLoad();
    observeAppearanceAndPreferences();
    CGDisplayRegisterReconfigurationCallback(reconfigurationCallback, NULL);
    MMLog(BOLD CYAN "Listening for Display changes" RESET);

    CFRunLoopSourceRef rls = SCDynamicStoreCreateRunLoopSource(NULL, store, 0);
    assert(rls != NULL);
    MMLog(BOLD CYAN "Listening for User changes" RESET);

    // Check CGS Connection
    MMLog("--- Checking CGS Connection ---");
    CGSConnectionID cid = CGSMainConnectionID();
    MMLog("CGSMainConnectionID: %d", cid);

    // Apply the cape for the user on load (if configured)
    MMLog("--- Initial Cape Check ---");
    NSString *initialCapePath = appliedCapePathForUser(NSUserName());
    MMLog("Cape path: %s", initialCapePath ? initialCapePath.UTF8String : "(none)");
    if (initialCapePath) {
        MMLog("--- Applying initial cape ---");
        BOOL applySuccess = applyCapeAtPath(initialCapePath);
        MMLog("Initial apply result: %s", applySuccess ? "SUCCESS" : "FAILED");
    } else {
        MMLog("No cape configured - running in standby mode");
    }
    setCursorScale(defaultCursorScale());
    MMLog("Initial cursor scale applied");

    CFRunLoopAddSource(CFRunLoopGetCurrent(), rls, kCFRunLoopDefaultMode);
    MMLog("Entering run loop...");
    CFRunLoopRun();

    // Cleanup
    MMLog("Exiting run loop, cleaning up...");
    CFRunLoopSourceInvalidate(rls);
    CFRelease(rls);
    CFRelease(keys);
    CFRelease(key);
    CFRelease(store);

#ifdef DEBUG
    MCLoggerClose();
#endif
}

void startSessionMonitor(void) {
    static BOOL monitorStarted = NO;
    if (monitorStarted) return;
    monitorStarted = YES;
    MMLog("========================================");
    MMLog("=== SESSION MONITOR STARTED (in-app) ===");
    MMLog("========================================");

    SCDynamicStoreRef store = SCDynamicStoreCreate(NULL, CFSTR("com.apple.dts.ConsoleUser"), UserSpaceChanged, NULL);
    assert(store != NULL);

    CFStringRef key = SCDynamicStoreKeyCreateConsoleUser(NULL);
    assert(key != NULL);

    CFArrayRef keys = CFArrayCreate(NULL, (const void **)&key, 1, &kCFTypeArrayCallBacks);
    assert(keys != NULL);

    Boolean success = SCDynamicStoreSetNotificationKeys(store, keys, NULL);
    assert(success);

    observeAppearanceAndPreferences();
    CGDisplayRegisterReconfigurationCallback(reconfigurationCallback, NULL);
    MMLog(BOLD CYAN "Listening for Display changes" RESET);

    CFRunLoopSourceRef rls = SCDynamicStoreCreateRunLoopSource(NULL, store, 0);
    assert(rls != NULL);
    MMLog(BOLD CYAN "Listening for User changes" RESET);

    // Apply the cape for the user on load (if configured)
    NSString *initialCapePath = appliedCapePathForUser(NSUserName());
    if (initialCapePath) {
        BOOL applySuccess = applyCapeAtPathReapply(initialCapePath);
        MMLog("Initial apply result: %s", applySuccess ? "SUCCESS" : "FAILED");
    } else {
        MMLog("No cape configured - running in standby mode");
    }
    setCursorScale(defaultCursorScale());
    MMLog("Initial cursor scale applied");

    CFRunLoopAddSource(CFRunLoopGetMain(), rls, kCFRunLoopDefaultMode);
    MMLog("Session monitor attached to main run loop (non-blocking)");

    // Intentionally not releasing store/rls — they must stay alive
    // for the lifetime of the app to keep the session monitor active.
    CFRelease(keys);
    CFRelease(key);
}
