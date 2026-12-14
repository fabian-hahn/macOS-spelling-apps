/*
 * Generates assets for "Document Letters.app":
 *   - 37 single-layer shiny ruby-red glass .icon bundles (TileA..Z, Tile0..9, TileDot)
 *     using Apple's real SF Pro Bold system font outlined via CoreText.
 *   - 1 single-layer shiny ruby-red glass Shift-key AppIcon.icon.
 *   - 1 huge 3400x2200 uniform seamless light wood tabletop image (light-wood-bg.png).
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

static NSString *svgPathForSystemFontString(NSString *text, CGFloat fontSize, CGFloat cxTarget, CGFloat cyTarget) {
    NSFont *nsFont = [NSFont systemFontOfSize:fontSize weight:NSFontWeightBold];
    CTFontRef ctFont = (__bridge CTFontRef)nsFont;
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

    CGRect bbox = CGPathGetPathBoundingBox(combined);
    SVGPathCtx sctx;
    sctx.d = [NSMutableString string];
    sctx.offsetX = cxTarget - CGRectGetMidX(bbox);
    sctx.offsetY = (1024.0 - cyTarget) - CGRectGetMidY(bbox);
    sctx.flipH = 1024.0;
    CGPathApply(combined, &sctx, svgPathApplier);
    CGPathRelease(combined);
    return sctx.d;
}

/* Single shiny ruby-red block of glass containing the crisp white SF Pro glyph. */
static NSString *singleLayerRedGlassSVG(NSString *ch) {
    NSString *glyphPath = svgPathForSystemFontString(ch, 590.0, 512.0, 516.0);
    return [NSString stringWithFormat:
            @"<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 1024 1024\" width=\"1024\" height=\"1024\">\n"
            @"  <defs>\n"
            @"    <linearGradient id=\"rubyBody\" x1=\"0.15\" y1=\"0\" x2=\"0.85\" y2=\"1\">\n"
            @"      <stop offset=\"0%%\" stop-color=\"#FF4B5C\"/>\n"
            @"      <stop offset=\"42%%\" stop-color=\"#E01432\"/>\n"
            @"      <stop offset=\"100%%\" stop-color=\"#8E061B\"/>\n"
            @"    </linearGradient>\n"
            @"    <linearGradient id=\"topGloss\" x1=\"0\" y1=\"0\" x2=\"0\" y2=\"1\">\n"
            @"      <stop offset=\"0%%\" stop-color=\"#FFFFFF\" stop-opacity=\"0.62\"/>\n"
            @"      <stop offset=\"48%%\" stop-color=\"#FFD6DC\" stop-opacity=\"0.16\"/>\n"
            @"      <stop offset=\"100%%\" stop-color=\"#FFFFFF\" stop-opacity=\"0.0\"/>\n"
            @"    </linearGradient>\n"
            @"    <linearGradient id=\"glassRim\" x1=\"0\" y1=\"0\" x2=\"1\" y2=\"1\">\n"
            @"      <stop offset=\"0%%\" stop-color=\"#FFFFFF\" stop-opacity=\"0.85\"/>\n"
            @"      <stop offset=\"45%%\" stop-color=\"#FF8FA0\" stop-opacity=\"0.28\"/>\n"
            @"      <stop offset=\"100%%\" stop-color=\"#4A020C\" stop-opacity=\"0.75\"/>\n"
            @"    </linearGradient>\n"
            @"    <radialGradient id=\"innerGlow\" cx=\"0.5\" cy=\"0.88\" r=\"0.65\">\n"
            @"      <stop offset=\"0%%\" stop-color=\"#FF6B7A\" stop-opacity=\"0.48\"/>\n"
            @"      <stop offset=\"100%%\" stop-color=\"#FF6B7A\" stop-opacity=\"0.0\"/>\n"
            @"    </radialGradient>\n"
            @"  </defs>\n"
            @"  <rect x=\"18\" y=\"18\" width=\"988\" height=\"988\" rx=\"216\" ry=\"216\" fill=\"url(#rubyBody)\" stroke=\"url(#glassRim)\" stroke-width=\"16\"/>\n"
            @"  <rect x=\"34\" y=\"34\" width=\"956\" height=\"956\" rx=\"200\" ry=\"200\" fill=\"url(#innerGlow)\"/>\n"
            @"  <path d=\"M 218 46 L 806 46 C 905 46 978 119 978 218 L 978 395 C 805 470 219 470 46 395 L 46 218 C 46 119 119 46 218 46 Z\" fill=\"url(#topGloss)\"/>\n"
            @"  <path d=\"%@\" fill=\"#5C0310\" fill-opacity=\"0.38\" transform=\"translate(0,12)\"/>\n"
            @"  <path d=\"%@\" fill=\"#FFFFFF\" fill-opacity=\"0.96\"/>\n"
            @"</svg>\n",
            glyphPath, glyphPath];
}

/* Single shiny ruby-red block of glass containing a bold baseline period "." for "._-". */
static NSString *singleLayerRedGlassDotSVG(void) {
    return
    @"<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 1024 1024\" width=\"1024\" height=\"1024\">\n"
    @"  <defs>\n"
    @"    <linearGradient id=\"rubyBody\" x1=\"0.15\" y1=\"0\" x2=\"0.85\" y2=\"1\">\n"
    @"      <stop offset=\"0%\" stop-color=\"#FF4B5C\"/>\n"
    @"      <stop offset=\"42%\" stop-color=\"#E01432\"/>\n"
    @"      <stop offset=\"100%\" stop-color=\"#8E061B\"/>\n"
    @"    </linearGradient>\n"
    @"    <linearGradient id=\"topGloss\" x1=\"0\" y1=\"0\" x2=\"0\" y2=\"1\">\n"
    @"      <stop offset=\"0%\" stop-color=\"#FFFFFF\" stop-opacity=\"0.62\"/>\n"
    @"      <stop offset=\"48%\" stop-color=\"#FFD6DC\" stop-opacity=\"0.16\"/>\n"
    @"      <stop offset=\"100%\" stop-color=\"#FFFFFF\" stop-opacity=\"0.0\"/>\n"
    @"    </linearGradient>\n"
    @"    <linearGradient id=\"glassRim\" x1=\"0\" y1=\"0\" x2=\"1\" y2=\"1\">\n"
    @"      <stop offset=\"0%\" stop-color=\"#FFFFFF\" stop-opacity=\"0.85\"/>\n"
    @"      <stop offset=\"45%\" stop-color=\"#FF8FA0\" stop-opacity=\"0.28\"/>\n"
    @"      <stop offset=\"100%\" stop-color=\"#4A020C\" stop-opacity=\"0.75\"/>\n"
    @"    </linearGradient>\n"
    @"    <radialGradient id=\"innerGlow\" cx=\"0.5\" cy=\"0.88\" r=\"0.65\">\n"
    @"      <stop offset=\"0%\" stop-color=\"#FF6B7A\" stop-opacity=\"0.48\"/>\n"
    @"      <stop offset=\"100%\" stop-color=\"#FF6B7A\" stop-opacity=\"0.0\"/>\n"
    @"    </radialGradient>\n"
    @"  </defs>\n"
    @"  <rect x=\"18\" y=\"18\" width=\"988\" height=\"988\" rx=\"216\" ry=\"216\" fill=\"url(#rubyBody)\" stroke=\"url(#glassRim)\" stroke-width=\"16\"/>\n"
    @"  <rect x=\"34\" y=\"34\" width=\"956\" height=\"956\" rx=\"200\" ry=\"200\" fill=\"url(#innerGlow)\"/>\n"
    @"  <path d=\"M 218 46 L 806 46 C 905 46 978 119 978 218 L 978 395 C 805 470 219 470 46 395 L 46 218 C 46 119 119 46 218 46 Z\" fill=\"url(#topGloss)\"/>\n"
    @"  <circle cx=\"512\" cy=\"658\" r=\"82\" fill=\"#5C0310\" fill-opacity=\"0.38\" transform=\"translate(0,12)\"/>\n"
    @"  <circle cx=\"512\" cy=\"658\" r=\"82\" fill=\"#FFFFFF\" fill-opacity=\"0.96\"/>\n"
    @"</svg>\n";
}

/* Single shiny ruby-red block of glass containing a crisp macOS Shift key arrow (⇧). */
static NSString *shiftKeyAppIconSVG(void) {
    return
    @"<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 1024 1024\" width=\"1024\" height=\"1024\">\n"
    @"  <defs>\n"
    @"    <linearGradient id=\"rubyBody\" x1=\"0.15\" y1=\"0\" x2=\"0.85\" y2=\"1\">\n"
    @"      <stop offset=\"0%\" stop-color=\"#FF4B5C\"/>\n"
    @"      <stop offset=\"42%\" stop-color=\"#E01432\"/>\n"
    @"      <stop offset=\"100%\" stop-color=\"#8E061B\"/>\n"
    @"    </linearGradient>\n"
    @"    <linearGradient id=\"topGloss\" x1=\"0\" y1=\"0\" x2=\"0\" y2=\"1\">\n"
    @"      <stop offset=\"0%\" stop-color=\"#FFFFFF\" stop-opacity=\"0.62\"/>\n"
    @"      <stop offset=\"48%\" stop-color=\"#FFD6DC\" stop-opacity=\"0.16\"/>\n"
    @"      <stop offset=\"100%\" stop-color=\"#FFFFFF\" stop-opacity=\"0.0\"/>\n"
    @"    </linearGradient>\n"
    @"    <linearGradient id=\"glassRim\" x1=\"0\" y1=\"0\" x2=\"1\" y2=\"1\">\n"
    @"      <stop offset=\"0%\" stop-color=\"#FFFFFF\" stop-opacity=\"0.85\"/>\n"
    @"      <stop offset=\"45%\" stop-color=\"#FF8FA0\" stop-opacity=\"0.28\"/>\n"
    @"      <stop offset=\"100%\" stop-color=\"#4A020C\" stop-opacity=\"0.75\"/>\n"
    @"    </linearGradient>\n"
    @"    <radialGradient id=\"innerGlow\" cx=\"0.5\" cy=\"0.88\" r=\"0.65\">\n"
    @"      <stop offset=\"0%\" stop-color=\"#FF6B7A\" stop-opacity=\"0.48\"/>\n"
    @"      <stop offset=\"100%\" stop-color=\"#FF6B7A\" stop-opacity=\"0.0\"/>\n"
    @"    </radialGradient>\n"
    @"  </defs>\n"
    @"  <rect x=\"18\" y=\"18\" width=\"988\" height=\"988\" rx=\"216\" ry=\"216\" fill=\"url(#rubyBody)\" stroke=\"url(#glassRim)\" stroke-width=\"16\"/>\n"
    @"  <rect x=\"34\" y=\"34\" width=\"956\" height=\"956\" rx=\"200\" ry=\"200\" fill=\"url(#innerGlow)\"/>\n"
    @"  <path d=\"M 218 46 L 806 46 C 905 46 978 119 978 218 L 978 395 C 805 470 219 470 46 395 L 46 218 C 46 119 119 46 218 46 Z\" fill=\"url(#topGloss)\"/>\n"
    @"  <path d=\"M 512 246 L 764 520 L 620 520 L 620 770 L 404 770 L 404 520 L 260 520 Z\" fill=\"none\" stroke=\"#5C0310\" stroke-opacity=\"0.38\" stroke-width=\"62\" stroke-linejoin=\"round\" stroke-linecap=\"round\" transform=\"translate(0,12)\"/>\n"
    @"  <path d=\"M 512 246 L 764 520 L 620 520 L 620 770 L 404 770 L 404 520 L 260 520 Z\" fill=\"none\" stroke=\"#FFFFFF\" stroke-opacity=\"0.96\" stroke-width=\"62\" stroke-linejoin=\"round\" stroke-linecap=\"round\"/>\n"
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

static void writeSingleLayerTileIconBundle(NSString *bundleDir, NSString *svgFile, NSString *layerName) {
    NSFileManager *fm = [NSFileManager defaultManager];
    NSString *assetsDir = [bundleDir stringByAppendingPathComponent:@"Assets"];
    [fm createDirectoryAtPath:assetsDir withIntermediateDirectories:YES attributes:nil error:NULL];

    /* Strictly ONE layer inside ONE group — shiny red block of Liquid Glass! */
    NSDictionary *iconJSON = @{
        @"fill": @{
            @"linear-gradient": @[
                @"display-p3:0.92,0.12,0.22,1.000",
                @"display-p3:0.58,0.03,0.11,1.000"
            ],
            @"orientation": @{
                @"start": @{ @"x": @0.15, @"y": @0.0 },
                @"stop":  @{ @"x": @0.85, @"y": @1.0 }
            }
        },
        @"groups": @[
            @{
                @"name": @"RedGlassBlock",
                @"shadow": @{ @"kind": @"layer-color", @"opacity": @0.55 },
                @"translucency": @{ @"enabled": @YES, @"value": @0.30 },
                @"layers": @[
                    @{ @"image-name": svgFile, @"name": layerName, @"glass": @YES }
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

static void writeShiftAppIconBundle(NSString *bundleDir) {
    NSFileManager *fm = [NSFileManager defaultManager];
    [fm removeItemAtPath:bundleDir error:NULL];
    NSString *assetsDir = [bundleDir stringByAppendingPathComponent:@"Assets"];
    [fm createDirectoryAtPath:assetsDir withIntermediateDirectories:YES attributes:nil error:NULL];
    [shiftKeyAppIconSVG() writeToFile:[assetsDir stringByAppendingPathComponent:@"ShiftKey.svg"]
                           atomically:YES encoding:NSUTF8StringEncoding error:NULL];
    writeSingleLayerTileIconBundle(bundleDir, @"ShiftKey.svg", @"ShiftKey");
}

int main(int argc, const char *argv[]) {
    @autoreleasepool {
        NSString *resDir = (argc > 1) ? [NSString stringWithUTF8String:argv[1]] : @"Resources";
        NSFileManager *fm = [NSFileManager defaultManager];
        [fm createDirectoryAtPath:resDir withIntermediateDirectories:YES attributes:nil error:NULL];

        /* 26 letters A..Z */
        for (int i = 0; i < 26; i++) {
            NSString *ch = [NSString stringWithFormat:@"%c", 'A' + i];
            NSString *bundleDir = [resDir stringByAppendingPathComponent:[NSString stringWithFormat:@"Tile%@.icon", ch]];
            NSString *assetsDir = [bundleDir stringByAppendingPathComponent:@"Assets"];
            [fm createDirectoryAtPath:assetsDir withIntermediateDirectories:YES attributes:nil error:NULL];

            NSString *svgFile = [NSString stringWithFormat:@"RedGlass%@.svg", ch];
            [singleLayerRedGlassSVG(ch) writeToFile:[assetsDir stringByAppendingPathComponent:svgFile]
                                         atomically:YES encoding:NSUTF8StringEncoding error:NULL];
            writeSingleLayerTileIconBundle(bundleDir, svgFile, [NSString stringWithFormat:@"RedGlass%@", ch]);
        }

        /* 10 digits 0..9 */
        for (int d = 0; d < 10; d++) {
            NSString *ch = [NSString stringWithFormat:@"%d", d];
            NSString *bundleDir = [resDir stringByAppendingPathComponent:[NSString stringWithFormat:@"Tile%@.icon", ch]];
            NSString *assetsDir = [bundleDir stringByAppendingPathComponent:@"Assets"];
            [fm createDirectoryAtPath:assetsDir withIntermediateDirectories:YES attributes:nil error:NULL];

            NSString *svgFile = [NSString stringWithFormat:@"RedGlass%@.svg", ch];
            [singleLayerRedGlassSVG(ch) writeToFile:[assetsDir stringByAppendingPathComponent:svgFile]
                                         atomically:YES encoding:NSUTF8StringEncoding error:NULL];
            writeSingleLayerTileIconBundle(bundleDir, svgFile, [NSString stringWithFormat:@"RedGlass%@", ch]);
        }

        /* 1 period "." tile for extension "._-" */
        {
            NSString *bundleDir = [resDir stringByAppendingPathComponent:@"TileDot.icon"];
            NSString *assetsDir = [bundleDir stringByAppendingPathComponent:@"Assets"];
            [fm createDirectoryAtPath:assetsDir withIntermediateDirectories:YES attributes:nil error:NULL];
            [singleLayerRedGlassDotSVG() writeToFile:[assetsDir stringByAppendingPathComponent:@"RedGlassDot.svg"]
                                          atomically:YES encoding:NSUTF8StringEncoding error:NULL];
            writeSingleLayerTileIconBundle(bundleDir, @"RedGlassDot.svg", @"RedGlassDot");
        }

        /* Shiny ruby-red glass Shift-key AppIcon */
        writeShiftAppIconBundle([resDir stringByAppendingPathComponent:@"AppIcon.icon"]);
        [fm removeItemAtPath:[resDir stringByAppendingPathComponent:@"GhostAppIcon512.png"] error:NULL];

        /* Huge uniform seamless light wood tabletop */
        writeLightWoodBackground([resDir stringByAppendingPathComponent:@"light-wood-bg.png"]);

        printf("Generated 37 single-layer red glass tiles (A-Z, 0-9, .) + Shift-key AppIcon + 3400x2200 light wood bg in %s\n",
               [resDir UTF8String]);
    }
    return 0;
}
