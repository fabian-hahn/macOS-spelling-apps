/*
 * Generates assets for "Xmas 2026.app":
 *   - 44 candy-red keycap .icon bundles (TileA..Z, Tile0..9, TileDot, TileComma, TileExcl, TileDash, TileAE/OE/UE/SZ)
 *     with Fira Sans Bold glyphs outlined via CoreText. Single edge: the shading layer is
 *     full-bleed, so the icon mask is the only outline.
 *   - 1 matching Shift-key AppIcon.icon.
 *   - optionally (--wood) the 3400x2200 uniform light wood base (light-wood-bg.png).
 */
#import <Cocoa/Cocoa.h>
#import <CoreText/CoreText.h>

typedef struct {
    NSMutableString *d;
    CGFloat offsetX;
    CGFloat offsetY;
    CGFloat flipH;
} SVGPathCtx;

static void svgPathApplier(void *info, const CGPathElement *el) {
    SVGPathCtx *ctx = (SVGPathCtx *)info;
    const CGPoint *p = el->points;
    CGFloat ox = ctx->offsetX, oy = ctx->offsetY, H = ctx->flipH;
    switch (el->type) {
        case kCGPathElementMoveToPoint:
            [ctx->d appendFormat:@"M%.2f %.2f ", p[0].x + ox, H - (p[0].y + oy)];
            break;
        case kCGPathElementAddLineToPoint:
            [ctx->d appendFormat:@"L%.2f %.2f ", p[0].x + ox, H - (p[0].y + oy)];
            break;
        case kCGPathElementAddQuadCurveToPoint:
            [ctx->d appendFormat:@"Q%.2f %.2f %.2f %.2f ",
             p[0].x + ox, H - (p[0].y + oy),
             p[1].x + ox, H - (p[1].y + oy)];
            break;
        case kCGPathElementAddCurveToPoint:
            [ctx->d appendFormat:@"C%.2f %.2f %.2f %.2f %.2f %.2f ",
             p[0].x + ox, H - (p[0].y + oy),
             p[1].x + ox, H - (p[1].y + oy),
             p[2].x + ox, H - (p[2].y + oy)];
            break;
        case kCGPathElementCloseSubpath:
            [ctx->d appendString:@"Z "];
            break;
    }
}

/* Keycap font: Fira Sans Bold (SIL OFL; outlines are embedded as SVG paths). Falls back to SF Pro Bold. */
static CTFontRef keycapFont(CGFloat size) {
    CTFontRef f = CTFontCreateWithName(CFSTR("FiraSans-Bold"), size, NULL);
    NSString *ps = CFBridgingRelease(CTFontCopyPostScriptName(f));
    if (![ps isEqualToString:@"FiraSans-Bold"]) {
        fprintf(stderr, "warning: Fira Sans Bold not installed, falling back to SF Pro Bold\n");
        CFRelease(f);
        NSFont *sys = [NSFont systemFontOfSize:size weight:NSFontWeightBold];
        f = (CTFontRef)CFRetain((__bridge CTFontRef)sys);
    }
    return f;
}

/* Outlines one character; horizontally centered on its bounding box, vertically placed so the
 * font's cap height is centered on cyTarget (so "." sits on the baseline and "!" spans cap height). */
static NSString *svgPathForText(CTFontRef ctFont, NSString *text, CGFloat cxTarget, CGFloat cyTarget, CGFloat *outWidth);
static NSString *svgPathForKeycapChar(NSString *text, CGFloat fontSize, CGFloat cxTarget, CGFloat cyTarget) {
    return svgPathForText(keycapFont(fontSize), text, cxTarget, cyTarget, NULL);
}

/* Outlines a string in the given font (consumes ctFont); see svgPathForKeycapChar for placement. */
static NSString *svgPathForText(CTFontRef ctFont, NSString *text, CGFloat cxTarget, CGFloat cyTarget, CGFloat *outWidth) {
    NSDictionary *attrs = @{ (id)kCTFontAttributeName: (__bridge id)ctFont };
    NSAttributedString *attrStr = [[NSAttributedString alloc] initWithString:text attributes:attrs];
    CTLineRef line = CTLineCreateWithAttributedString((__bridge CFAttributedStringRef)attrStr);

    CGMutablePathRef combined = CGPathCreateMutable();
    CFArrayRef runs = CTLineGetGlyphRuns(line);
    for (CFIndex r = 0; r < CFArrayGetCount(runs); r++) {
        CTRunRef run = (CTRunRef)CFArrayGetValueAtIndex(runs, r);
        CTFontRef runFont = (CTFontRef)CFDictionaryGetValue(CTRunGetAttributes(run), kCTFontAttributeName);
        for (CFIndex g = 0; g < CTRunGetGlyphCount(run); g++) {
            CGGlyph glyph;
            CGPoint pos;
            CTRunGetGlyphs(run, CFRangeMake(g, 1), &glyph);
            CTRunGetPositions(run, CFRangeMake(g, 1), &pos);
            CGPathRef gp = CTFontCreatePathForGlyph(runFont, glyph, NULL);
            if (gp) {
                CGAffineTransform t = CGAffineTransformMakeTranslation(pos.x, pos.y);
                CGPathAddPath(combined, &t, gp);
                CGPathRelease(gp);
            }
        }
    }
    CFRelease(line);
    CGFloat capH = CTFontGetCapHeight(ctFont);
    CFRelease(ctFont);

    CGRect bbox = CGPathGetPathBoundingBox(combined);
    if (outWidth) *outWidth = bbox.size.width;
    SVGPathCtx sctx;
    sctx.d = [NSMutableString string];
    sctx.offsetX = cxTarget - CGRectGetMidX(bbox);
    sctx.offsetY = (1024.0 - cyTarget) - capH / 2.0;
    sctx.flipH = 1024.0;
    CGPathApply(combined, &sctx, svgPathApplier);
    CGPathRelease(combined);
    return sctx.d;
}

/* Foreground glyph layer: plain white shape; Icon Composer renders it as Liquid Glass. */
static NSString *keycapGlyphSVG(NSString *ch) {
    NSString *glyphPath = svgPathForKeycapChar(ch, 660.0, 512.0, 512.0);
    return [NSString stringWithFormat:
            @"<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 1024 1024\" width=\"1024\" height=\"1024\">\n"
            @"  <path d=\"%@\" fill=\"#FFFFFF\"/>\n"
            @"</svg>\n", glyphPath];
}

/* Disk-image volume icon: "2027" in Fira Sans Bold (four digits on one key, unlike the Shift-arrow app icon,
 * so the mounted disk is not mistaken for the app). Sized so the digits span ~70% of the key. */
static NSString *volumeIconGlyphSVG(void) {
    CTFontRef probe = CTFontCreateWithName(CFSTR("FiraSans-Bold"), 100, NULL);
    NSString *ps = CFBridgingRelease(CTFontCopyPostScriptName(probe));
    if (![ps isEqualToString:@"FiraSans-Bold"]) fprintf(stderr, "warning: Fira Sans Bold not installed, using %s\n", ps.UTF8String);
    CGFloat w100 = 0;
    svgPathForText(probe, @"2027", 512, 512, &w100);
    CGFloat size = 100.0 * 720.0 / w100;
    NSString *d = svgPathForText(CTFontCreateWithName(CFSTR("FiraSans-Bold"), size, NULL), @"2027", 512, 512, NULL);
    return [NSString stringWithFormat:
            @"<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 1024 1024\" width=\"1024\" height=\"1024\">\n"
            @"  <path d=\"%@\" fill=\"#FFFFFF\"/>\n"
            @"</svg>\n", d];
}

/* Shift key arrow (⇧) glyph layer. */
static NSString *shiftKeyGlyphSVG(void) {
    return
    @"<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 1024 1024\" width=\"1024\" height=\"1024\">\n"
    /* smaller arrow (75%) anchored at the bottom of the key, horizontally centered */
    @"  <path d=\"M 512 236 L 774 520 L 626 520 L 626 780 L 398 780 L 398 520 L 250 520 Z\" transform=\"translate(512 846) scale(0.75) translate(-512 -780)\" fill=\"none\" stroke=\"#FFFFFF\" stroke-width=\"74\" stroke-linejoin=\"round\" stroke-linecap=\"round\"/>\n"
    @"</svg>\n";
}

/* Full-bleed keycap shading (no rounded rect of its own -> the icon mask is the ONLY edge):
 * soft polished sheen in the upper half, a gently dished center and a darker lower lip. */
static NSString *keycapShadeSVG(void) {
    return
    @"<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 1024 1024\" width=\"1024\" height=\"1024\">\n"
    @"  <defs>\n"
    @"    <linearGradient id=\"sheen\" x1=\"0\" y1=\"0\" x2=\"0\" y2=\"1\">\n"
    @"      <stop offset=\"0%\" stop-color=\"#FFFFFF\" stop-opacity=\"0.34\"/>\n"
    @"      <stop offset=\"38%\" stop-color=\"#FFFFFF\" stop-opacity=\"0.10\"/>\n"
    @"      <stop offset=\"52%\" stop-color=\"#FFFFFF\" stop-opacity=\"0\"/>\n"
    @"    </linearGradient>\n"
    @"    <radialGradient id=\"dish\" cx=\"0.5\" cy=\"0.5\" r=\"0.5\">\n"
    @"      <stop offset=\"0%\" stop-color=\"#000000\" stop-opacity=\"0.10\"/>\n"
    @"      <stop offset=\"70%\" stop-color=\"#000000\" stop-opacity=\"0.02\"/>\n"
    @"      <stop offset=\"100%\" stop-color=\"#000000\" stop-opacity=\"0\"/>\n"
    @"    </radialGradient>\n"
    @"    <linearGradient id=\"lip\" x1=\"0\" y1=\"0\" x2=\"0\" y2=\"1\">\n"
    @"      <stop offset=\"0%\" stop-color=\"#000000\" stop-opacity=\"0\"/>\n"
    @"      <stop offset=\"72%\" stop-color=\"#000000\" stop-opacity=\"0\"/>\n"
    @"      <stop offset=\"100%\" stop-color=\"#000000\" stop-opacity=\"0.16\"/>\n"
    @"    </linearGradient>\n"
    @"  </defs>\n"
    @"  <rect x=\"0\" y=\"0\" width=\"1024\" height=\"1024\" fill=\"url(#lip)\"/>\n"
    @"  <rect x=\"0\" y=\"0\" width=\"1024\" height=\"1024\" fill=\"url(#dish)\"/>\n"
    @"  <ellipse cx=\"512\" cy=\"250\" rx=\"640\" ry=\"330\" fill=\"url(#sheen)\"/>\n"
    @"</svg>\n";
}

/* Generates a huge 3400x2200 uniform seamless LIGHT birch/maple wood background PNG. */
static void writeLightWoodBackground(NSString *outPath) {
    const int W = 3400;
    const int H = 2200;
    NSBitmapImageRep *rep = [[NSBitmapImageRep alloc]
                             initWithBitmapDataPlanes:NULL pixelsWide:W pixelsHigh:H
                             bitsPerSample:8 samplesPerPixel:4 hasAlpha:YES isPlanar:NO
                             colorSpaceName:NSCalibratedRGBColorSpace bytesPerRow:0 bitsPerPixel:0];
    [NSGraphicsContext saveGraphicsState];
    NSGraphicsContext *ctx = [NSGraphicsContext graphicsContextWithBitmapImageRep:rep];
    [NSGraphicsContext setCurrentContext:ctx];
    [ctx setShouldAntialias:YES];

    /* Warm, light birch / maple base tone (uniform, zero plank seams!) */
    [[NSColor colorWithCalibratedRed:0.90 green:0.82 blue:0.69 alpha:1.0] setFill];
    NSRectFill(NSMakeRect(0, 0, W, H));

    /* Subtle continuous organic horizontal wood grain fibers */
    srand(108);
    for (int y = 0; y < H; y += 11) {
        CGFloat fy = y + ((rand() % 7) - 3);
        CGFloat amp = 3.0 + (rand() % 6);
        CGFloat op = 0.045 + (rand() % 6) * 0.008;
        if (rand() % 3 != 0) {
            [[NSColor colorWithCalibratedRed:0.62 green:0.46 blue:0.28 alpha:op] setStroke];
        } else {
            [[NSColor colorWithCalibratedRed:1.0 green:0.96 blue:0.88 alpha:op * 1.1] setStroke];
        }
        NSBezierPath *line = [NSBezierPath bezierPath];
        [line setLineWidth:(1.5 + (rand() % 3))];
        [line moveToPoint:NSMakePoint(0, fy)];
        for (int x = 425; x <= W + 425; x += 425) {
            CGFloat dy = ((rand() % 200) / 100.0 - 1.0) * amp;
            [line curveToPoint:NSMakePoint(x, fy + dy)
                 controlPoint1:NSMakePoint(x - 280, fy - dy)
                 controlPoint2:NSMakePoint(x - 140, fy + dy * 1.1)];
        }
        [line stroke];
    }

    [NSGraphicsContext restoreGraphicsState];
    [[rep representationUsingType:NSBitmapImageFileTypePNG properties:@{}] writeToFile:outPath atomically:YES];
}

/* One keycap .icon bundle: darker-red gradient fill, a non-glass full-bleed shading layer
 * and a white Liquid Glass glyph layer. */
static void writeKeycapIconBundle(NSString *bundleDir, NSString *glyphSVG, NSString *layerName) {
    NSFileManager *fm = [NSFileManager defaultManager];
    [fm removeItemAtPath:bundleDir error:NULL];
    NSString *assetsDir = [bundleDir stringByAppendingPathComponent:@"Assets"];
    [fm createDirectoryAtPath:assetsDir withIntermediateDirectories:YES attributes:nil error:NULL];
    NSString *glyphFile = [layerName stringByAppendingString:@".svg"];
    [glyphSVG writeToFile:[assetsDir stringByAppendingPathComponent:glyphFile]
               atomically:YES encoding:NSUTF8StringEncoding error:NULL];
    [keycapShadeSVG() writeToFile:[assetsDir stringByAppendingPathComponent:@"KeycapShade.svg"]
                       atomically:YES encoding:NSUTF8StringEncoding error:NULL];

    NSDictionary *iconJSON = @{
        @"fill": @{
            @"linear-gradient": @[
                @"display-p3:0.90,0.08,0.12,1.000",
                @"display-p3:0.62,0.02,0.07,1.000"
            ],
            @"orientation": @{
                @"start": @{ @"x": @0.5, @"y": @0.0 },
                @"stop":  @{ @"x": @0.5, @"y": @1.0 }
            }
        },
        @"groups": @[
            @{
                @"name": @"Glyph",
                @"shadow": @{ @"kind": @"neutral", @"opacity": @0.45 },
                @"translucency": @{ @"enabled": @YES, @"value": @0.15 },
                @"layers": @[
                    @{ @"image-name": glyphFile, @"name": layerName, @"glass": @YES }
                ]
            },
            @{
                @"name": @"Keycap",
                @"layers": @[
                    @{ @"image-name": @"KeycapShade.svg", @"name": @"KeycapShade", @"glass": @NO }
                ]
            }
        ],
        @"supported-platforms": @{
            @"squares": @"shared"
        }
    };
    NSData *jsonData = [NSJSONSerialization dataWithJSONObject:iconJSON options:NSJSONWritingPrettyPrinted error:NULL];
    [jsonData writeToFile:[bundleDir stringByAppendingPathComponent:@"icon.json"] atomically:YES];
}

int main(int argc, const char *argv[]) {
    @autoreleasepool {
        NSString *resDir = (argc > 1) ? [NSString stringWithUTF8String:argv[1]] : @"Resources";
        BOOL withWood = (argc > 2) && strcmp(argv[2], "--wood") == 0;
        NSFileManager *fm = [NSFileManager defaultManager];
        [fm createDirectoryAtPath:resDir withIntermediateDirectories:YES attributes:nil error:NULL];

        NSMutableArray *chars = [NSMutableArray array];
        for (int i = 0; i < 26; i++) [chars addObject:[NSString stringWithFormat:@"%c", 'A' + i]];
        for (int d = 0; d < 10; d++) [chars addObject:[NSString stringWithFormat:@"%d", d]];
        for (NSString *ch in chars) {
            writeKeycapIconBundle([resDir stringByAppendingPathComponent:[NSString stringWithFormat:@"Tile%@.icon", ch]],
                                  keycapGlyphSVG(ch), [NSString stringWithFormat:@"Glyph%@", ch]);
        }
        /* "." (.dot_), "," (.komma_) and "!" (.!_) */
        writeKeycapIconBundle([resDir stringByAppendingPathComponent:@"TileDot.icon"], keycapGlyphSVG(@"."), @"GlyphDot");
        writeKeycapIconBundle([resDir stringByAppendingPathComponent:@"TileComma.icon"], keycapGlyphSVG(@","), @"GlyphComma");
        writeKeycapIconBundle([resDir stringByAppendingPathComponent:@"TileExcl.icon"], keycapGlyphSVG(@"!"), @"GlyphExcl");
        /* German letters: Ä Ö Ü and capital sharp s ẞ (U+1E9E) for extensions .AE_ .OE_ .UE_ .SZ_ */
        writeKeycapIconBundle([resDir stringByAppendingPathComponent:@"TileAE.icon"], keycapGlyphSVG(@"\u00C4"), @"GlyphAE");
        writeKeycapIconBundle([resDir stringByAppendingPathComponent:@"TileOE.icon"], keycapGlyphSVG(@"\u00D6"), @"GlyphOE");
        writeKeycapIconBundle([resDir stringByAppendingPathComponent:@"TileUE.icon"], keycapGlyphSVG(@"\u00DC"), @"GlyphUE");
        writeKeycapIconBundle([resDir stringByAppendingPathComponent:@"TileSZ.icon"], keycapGlyphSVG(@"\u1E9E"), @"GlyphSZ");
        /* en dash "–" (U+2013) for the "-" key, extension ".enhyp_" */
        writeKeycapIconBundle([resDir stringByAppendingPathComponent:@"TileDash.icon"], keycapGlyphSVG(@"\u2013"), @"GlyphDash");

        /* Shift-key AppIcon */
        writeKeycapIconBundle([resDir stringByAppendingPathComponent:@"AppIcon.icon"], shiftKeyGlyphSVG(), @"ShiftKey");

        /* "2027" volume icon for the mounted DMG (not part of the app bundle) */
        writeKeycapIconBundle([resDir stringByAppendingPathComponent:@"VolumeIcon.icon"], volumeIconGlyphSVG(), @"Glyph2027");

        /* The light wood base is regenerated only on request (it feeds generate_xmas_bg). */
        if (withWood) writeLightWoodBackground([resDir stringByAppendingPathComponent:@"light-wood-bg.png"]);

        printf("Generated 44 Fira Sans Bold candy-red keycaps (A-Z, 0-9, . , ! en dash, Ä Ö Ü ẞ) + Shift-key AppIcon + 2027 VolumeIcon in %s\n",
               [resDir UTF8String]);
    }
    return 0;
}
