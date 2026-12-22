#import "MCDefs.h"
#import <math.h>
#pragma mark - Cursor shadow compositing (ported from MaCursor MACCursorShadow)

// Shadow parameters in points. Values mirror MACCursorShadow.Parameters.standard.
typedef struct {
    CGFloat offsetX;
    CGFloat offsetY;
    CGFloat blur;
    CGFloat alpha;
    CGFloat supportRadius;
} MCShadowParameters;

// Point-space margins that must be added around a frame to contain the shadow.
typedef struct {
    CGFloat left;
    CGFloat top;
    CGFloat right;
    CGFloat bottom;
} MCShadowMargins;

static MCShadowParameters MCShadowStandardParameters(void) {
    MCShadowParameters p;
    p.offsetX = 2.0;
    p.offsetY = 2.0;
    p.blur = 3.0;
    p.alpha = 0.30;
    p.supportRadius = 8.0;
    return p;
}

static MCShadowMargins MCShadowMarginsForParameters(MCShadowParameters p) {
    MCShadowMargins m;
    m.left   = MAX(0.0, p.supportRadius - p.offsetX);
    m.top    = MAX(0.0, p.supportRadius - p.offsetY);
    m.right  = MAX(0.0, p.supportRadius + p.offsetX);
    m.bottom = MAX(0.0, p.supportRadius + p.offsetY);
    return m;
}

static CGContextRef _Nullable MCShadowCreateContext(NSUInteger width, NSUInteger height) {
    CGColorSpaceRef space = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    if (!space) return NULL;
    CGContextRef ctx = CGBitmapContextCreate(NULL, width, height, 8, 0, space,
                                             (CGBitmapInfo)kCGImageAlphaPremultipliedLast);
    CGColorSpaceRelease(space);
    return ctx;
}

// Computes the per-representation shadow layout. Returns NO when the geometry is
// unsupported (the caller then falls back to unshadowed registration).
static BOOL MCShadowLayout(CGImageRef source, NSUInteger frameCount, CGSize pointSize,
                           MCShadowParameters params, MCShadowMargins margins,
                           NSInteger *outScale, NSInteger *outLeft, NSInteger *outTop,
                           NSInteger *outRight, NSInteger *outBottom,
                           NSUInteger *outNewWidth, NSUInteger *outNewFrameHeight,
                           size_t *outWidth, size_t *outFrameHeight) {
    size_t width = CGImageGetWidth(source);
    size_t totalHeight = CGImageGetHeight(source);
    if (width == 0 || totalHeight == 0 || totalHeight % frameCount != 0) return NO;
    size_t frameHeight = totalHeight / frameCount;

    CGFloat rawScale = (CGFloat)width / pointSize.width;
    NSInteger scale = (NSInteger)round(rawScale);
    if (scale < 1 || scale > 16 || fabs((CGFloat)width - pointSize.width * scale) > 0.5 * scale) return NO;

    NSInteger left   = (NSInteger)round(margins.left * scale);
    NSInteger top    = (NSInteger)round(margins.top * scale);
    NSInteger right  = (NSInteger)round(margins.right * scale);
    NSInteger bottom = (NSInteger)round(margins.bottom * scale);

    NSUInteger newWidth = (NSUInteger)((NSInteger)width + left + right);
    NSUInteger newFrameHeight = (NSUInteger)((NSInteger)frameHeight + top + bottom);
    if (newWidth == 0 || newFrameHeight == 0) return NO;

    *outScale = scale; *outLeft = left; *outTop = top; *outRight = right; *outBottom = bottom;
    *outNewWidth = newWidth; *outNewFrameHeight = newFrameHeight;
    *outWidth = width; *outFrameHeight = frameHeight;
    return YES;
}

// Draws one frame into a padded context with the drop shadow baked in. Thread-safe:
// only read-only inputs are shared; the context is created and torn down here.
static CGImageRef _Nullable MCShadowSingleFrame(CGImageRef frame, NSInteger scale,
                                                MCShadowParameters params, CGColorRef shadowColor,
                                                NSInteger left, NSInteger bottom,
                                                NSUInteger newWidth, NSUInteger newFrameHeight) {
    CGContextRef ctx = MCShadowCreateContext(newWidth, newFrameHeight);
    if (!ctx) return NULL;
    CGContextClearRect(ctx, CGRectMake(0, 0, (CGFloat)newWidth, (CGFloat)newFrameHeight));
    CGContextSetInterpolationQuality(ctx, kCGInterpolationNone);
    CGContextSetShadowWithColor(ctx, CGSizeMake(params.offsetX * scale, -params.offsetY * scale),
                                params.blur * scale, shadowColor);
    CGContextDrawImage(ctx, CGRectMake((CGFloat)left, (CGFloat)bottom,
                                       (CGFloat)CGImageGetWidth(frame), (CGFloat)CGImageGetHeight(frame)),
                       frame);
    CGImageRef result = CGBitmapContextCreateImage(ctx);
    CGContextRelease(ctx);
    return result;
}

NSArray<id> * _Nullable MCShadowImagesAndAdjust(NSArray<id> *images,
                                                NSUInteger frameCount,
                                                CGSize pointSize,
                                                CGSize *outSize,
                                                CGPoint *outHotSpot) {
    if (images.count == 0) return nil;
    if (frameCount < 1 || frameCount > MCMaxFrameCount) return nil;
    if (!isfinite(pointSize.width) || !isfinite(pointSize.height) ||
        pointSize.width <= 0 || pointSize.height <= 0) return nil;

    MCShadowParameters params = MCShadowStandardParameters();
    MCShadowMargins margins = MCShadowMarginsForParameters(params);

    CGColorSpaceRef shadowSpace = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    if (!shadowSpace) return nil;
    CGFloat shadowComponents[4] = {0.0, 0.0, 0.0, params.alpha};
    CGColorRef shadowColor = CGColorCreate(shadowSpace, shadowComponents);
    CGColorSpaceRelease(shadowSpace);
    if (!shadowColor) return nil;

    NSUInteger repCount = images.count;
    NSMutableArray *output = [NSMutableArray arrayWithCapacity:repCount];

    if (frameCount > 1) {
        // Animated: shadow the frames of each representation in parallel across
        // CPU cores, then assemble the bottom-up sheet (same convention as
        // MCDownsampleSpriteSheetImage).
        for (NSUInteger repIdx = 0; repIdx < repCount; repIdx++) {
            CGImageRef source = (__bridge CGImageRef)images[repIdx];
            NSInteger scale, left, top, right, bottom;
            NSUInteger newWidth, newFrameHeight;
            size_t width, frameHeight;
            if (!MCShadowLayout(source, frameCount, pointSize, params, margins,
                                &scale, &left, &top, &right, &bottom,
                                &newWidth, &newFrameHeight, &width, &frameHeight)) {
                CGColorRelease(shadowColor);
                return nil;
            }

            CGImageRef *frames = calloc(frameCount, sizeof(CGImageRef));
            if (!frames) {
                CGColorRelease(shadowColor);
                return nil;
            }

            dispatch_apply(frameCount, DISPATCH_APPLY_AUTO, ^(size_t i) {
                CGRect cropRect = CGRectMake(0, (CGFloat)(i * frameHeight), (CGFloat)width, (CGFloat)frameHeight);
                CGImageRef frame = CGImageCreateWithImageInRect(source, cropRect);
                if (frame) {
                    frames[i] = MCShadowSingleFrame(frame, scale, params, shadowColor,
                                                    left, bottom, newWidth, newFrameHeight);
                    CGImageRelease(frame);
                }
            });

            BOOL ok = YES;
            for (NSUInteger i = 0; i < frameCount; i++) {
                if (!frames[i]) { ok = NO; break; }
            }
            if (!ok) {
                for (NSUInteger i = 0; i < frameCount; i++) {
                    if (frames[i]) CGImageRelease(frames[i]);
                }
                free(frames);
                CGColorRelease(shadowColor);
                return nil;
            }

            CGContextRef sheetCtx = MCShadowCreateContext(newWidth, newFrameHeight * frameCount);
            if (!sheetCtx) {
                for (NSUInteger i = 0; i < frameCount; i++) CGImageRelease(frames[i]);
                free(frames);
                CGColorRelease(shadowColor);
                return nil;
            }
            CGContextClearRect(sheetCtx, CGRectMake(0, 0, (CGFloat)newWidth, (CGFloat)(newFrameHeight * frameCount)));
            CGContextSetInterpolationQuality(sheetCtx, kCGInterpolationNone);
            for (NSUInteger i = 0; i < frameCount; i++) {
                CGContextDrawImage(sheetCtx,
                                   CGRectMake(0, (CGFloat)((frameCount - 1 - i) * newFrameHeight),
                                              (CGFloat)newWidth, (CGFloat)newFrameHeight),
                                   frames[i]);
                CGImageRelease(frames[i]);
            }
            free(frames);

            CGImageRef sheet = CGBitmapContextCreateImage(sheetCtx);
            CGContextRelease(sheetCtx);
            if (!sheet) {
                CGColorRelease(shadowColor);
                return nil;
            }
            [output addObject:(__bridge_transfer id)sheet];
        }
    } else {
        // Static: shadow each representation in parallel.
        CGImageRef *results = calloc(repCount, sizeof(CGImageRef));
        if (!results) {
            CGColorRelease(shadowColor);
            return nil;
        }

        dispatch_apply(repCount, DISPATCH_APPLY_AUTO, ^(size_t repIdx) {
            CGImageRef source = (__bridge CGImageRef)images[repIdx];
            NSInteger scale, left, top, right, bottom;
            NSUInteger newWidth, newFrameHeight;
            size_t width, frameHeight;
            if (MCShadowLayout(source, frameCount, pointSize, params, margins,
                               &scale, &left, &top, &right, &bottom,
                               &newWidth, &newFrameHeight, &width, &frameHeight)) {
                results[repIdx] = MCShadowSingleFrame(source, scale, params, shadowColor,
                                                      left, bottom, newWidth, newFrameHeight);
            }
        });

        for (NSUInteger i = 0; i < repCount; i++) {
            if (!results[i]) {
                for (NSUInteger j = 0; j < repCount; j++) {
                    if (results[j]) CGImageRelease(results[j]);
                }
                free(results);
                CGColorRelease(shadowColor);
                return nil;
            }
            [output addObject:(__bridge_transfer id)results[i]];
        }
        free(results);
    }

    CGColorRelease(shadowColor);

    // Expand registration geometry in points so the hotspot stays on the original
    // glyph. Mousecape never rescales during apply, so the point margins are 1:1.
    if (outSize) {
        outSize->width += (margins.left + margins.right);
        outSize->height += (margins.top + margins.bottom);
    }
    if (outHotSpot) {
        outHotSpot->x += margins.left;
        outHotSpot->y += margins.top;
    }

    return output;
}
