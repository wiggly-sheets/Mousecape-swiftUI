#import <Foundation/Foundation.h>

// Helper-only functions implemented in MousecapeHelper/HelperBridge.m
// (compiled into MousecapeEngine via a symlink). Declared here so the
// helper's Swift code can call them through the engine module.
const char* MCPrefsGetLastAppliedCapePath(void);
void MCSetPreferenceValue(id value, NSString *key);
void ResetCursorsToDefault(void);
void HelperLog(const char* message);
