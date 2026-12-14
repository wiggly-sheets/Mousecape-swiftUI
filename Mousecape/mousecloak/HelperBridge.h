#import <Foundation/Foundation.h>

// Helper-only functions implemented in MousecapeEngine/HelperBridge.swift
// (exported with @_cdecl). Declared here so the helper's Swift code can
// call them through the engine module.
const char* MCPrefsGetLastAppliedCapePath(void);
void MCSetPreferenceValue(id value, NSString *key);
void ResetCursorsToDefault(void);
void HelperLog(const char* message);
