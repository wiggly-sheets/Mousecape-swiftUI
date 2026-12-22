#import "MCPrefs.h"
#import "MCDefs.h"

// C globals that Swift cannot define (Swift has no @_cdecl for variables).
// Definitions moved verbatim from MCPrefs.m and MCDefs.m during the Swift
// port; all engine functions now live in Swift (MousecapeEngine/).

NSString *MCPreferencesAppliedCursorKey          = @"MCAppliedCursor";
NSString *MCPreferencesCursorScaleKey            = @"MCCursorScale";
NSString *MCPreferencesHandednessKey             = @"MCHandedness";
NSString *MCPreferencesLightCursorKey            = @"MCLightCursor";
NSString *MCPreferencesDarkCursorKey             = @"MCDarkCursor";
NSString *MCPreferencesAppearanceCursorsEnabledKey = @"MCAppearanceCursorsEnabled";
NSString *MCPreferencesBaseCursorKey             = @"MCBaseCursor";
NSString *MCPreferencesLastStartupSessionKey    = @"MCLastStartupSession";
NSString *MCPreferencesCursorShadowKey          = @"MCCursorShadow";
NSString *MCPreferencesPadCursorCanvasKey       = @"MCPadCursorCanvas";

NSString *defaultCursors[] = {
    @"com.apple.coregraphics.Arrow",
    @"com.apple.coregraphics.IBeam",
    @"com.apple.coregraphics.IBeamXOR",
    @"com.apple.coregraphics.Alias",
    @"com.apple.coregraphics.Copy",
    @"com.apple.coregraphics.Move",
    @"com.apple.coregraphics.ArrowCtx",
    @"com.apple.coregraphics.ArrowS",
    @"com.apple.coregraphics.IBeamS",
    @"com.apple.coregraphics.Wait",
    @"com.apple.coregraphics.Empty",
    nil };

NSString *MCErrorDomain = @"com.sdmj76.mousecape.error";
NSDictionary *cursorNameMap = nil;

const CGFloat   MCMaxHotspotValue                    = 31.99;
const NSUInteger MCMaxFrameCount                     = 512;
const NSInteger  MCMaxImportSize                     = 1024;
const CGFloat   MCCursorCreatorVersion               = 2.0;
const CGFloat   MCCursorParserVersion                = 2.0;

const NSString *MCCursorDictionaryMinimumVersionKey  = @"MinimumVersion";
const NSString *MCCursorDictionaryVersionKey         = @"Version";
const NSString *MCCursorDictionaryCursorsKey         = @"Cursors";
const NSString *MCCursorDictionaryAuthorKey          = @"Author";
const NSString *MCCursorDictionaryCloudKey           = @"Cloud";
const NSString *MCCursorDictionaryHiDPIKey           = @"HiDPI";
const NSString *MCCursorDictionaryIdentifierKey      = @"Identifier";
const NSString *MCCursorDictionaryCapeNameKey        = @"CapeName";
const NSString *MCCursorDictionaryCapeVersionKey     = @"CapeVersion";
const NSString *MCCapeDictionaryAnimateKey           = @"Animate";
const NSString *MCCursorDictionaryFrameCountKey      = @"FrameCount";
const NSString *MCCursorDictionaryFrameDuratiomKey   = @"FrameDuration";
const NSString *MCCursorDictionaryBaseFrameDurationKey = @"BaseFrameDuration";
const NSString *MCCursorDictionaryHotSpotXKey        = @"HotSpotX";
const NSString *MCCursorDictionaryHotSpotYKey        = @"HotSpotY";
const NSString *MCCursorDictionaryPointsWideKey      = @"PointsWide";
const NSString *MCCursorDictionaryPointsHighKey      = @"PointsHigh";
const NSString *MCCursorDictionaryRepresentationsKey = @"Representations";
