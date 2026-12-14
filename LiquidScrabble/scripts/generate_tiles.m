/*
 * Generates WoodTile.svg, RoundedFrame.svg, and 26 Apple System Font (SF Pro)
 * LetterA.svg .. LetterZ.svg vector files + 27 Icon Composer .icon bundles
 * (AppIcon.icon + TileA.icon .. TileZ.icon) for LiquidScrabble.
 *
 * Uses CoreText (CTFontCreatePathForGlyph on NSFont systemFontOfSize:weight:)
 * so every letter & Scrabble point numeral is an exact vector outline of
 * Apple's real SF Pro system font with zero external font dependencies!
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

/* Converts a string in Apple's real system font (SF Pro) into a centered SVG path `d` string. */
static NSString *svgPathForSystemFontString(NSString *text, CGFloat fontSize, CGFloat targetCenterX, CGFloat targetCenterY) {
    NSFont *nsFont = [NSFont systemFontOfSize:fontSize weight:NSFontWeightBold];
    CTFontRef ctFont = (__bridge CTFontRef)nsFont;

    NSDictionary *attrs = @{ (id)kCTFontAttributeName: (__bridge id)ctFont };
    NSAttributedString *attrStr = [[NSAttributedString alloc] initWithString:text attributes:attrs];
    CTLineRef line = CTLineCreateWithAttributedString((__bridge CFAttributedStringRef)attrStr);

    CGMutablePathRef combined = CGPathCreateMutable();
    CFArrayRef runs = CTLineGetGlyphRuns(line);
    CFIndex runCount = CFArrayGetCount(runs);
    for (CFIndex r = 0; r < runCount; r++) {
        CTRunRef run = (CTRunRef)CFArrayGetValueAtIndex(runs, r);
        CTFontRef runFont = (CTFontRef)CFDictionaryGetValue(CTRunGetAttributes(run), kCTFontAttributeName);
        CFIndex gCount = CTRunGetGlyphCount(run);
        for (CFIndex g = 0; g < gCount; g++) {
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
    CGFloat cx = CGRectGetMidX(bbox);
    CGFloat cy = CGRectGetMidY(bbox);

    /* SVG Y is top-down; CoreText Y is bottom-up, so targetCenterY in SVG = 1024 - targetCenterY in CT */
    CGFloat ctTargetY = 1024.0 - targetCenterY;
    SVGPathCtx sctx;
    sctx.d = [NSMutableString string];
    sctx.offsetX = targetCenterX - cx;
    sctx.offsetY = ctTargetY - cy;
    sctx.flipH = 1024.0;
    CGPathApply(combined, &sctx, svgPathApplier);
    CGPathRelease(combined);
    return sctx.d;
}

static NSString *woodSVG(void) {
    return
    @"<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 1024 1024\" width=\"1024\" height=\"1024\">\n"
    @"  <defs>\n"
    @"    <linearGradient id=\"woodBase\" x1=\"0\" y1=\"0\" x2=\"1\" y2=\"1\">\n"
    @"      <stop offset=\"0%\" stop-color=\"#F5DFB0\"/>\n"
    @"      <stop offset=\"45%\" stop-color=\"#E8C688\"/>\n"
    @"      <stop offset=\"100%\" stop-color=\"#CFA15B\"/>\n"
    @"    </linearGradient>\n"
    @"    <linearGradient id=\"woodBevel\" x1=\"0\" y1=\"0\" x2=\"0\" y2=\"1\">\n"
    @"      <stop offset=\"0%\" stop-color=\"#FFF6E0\" stop-opacity=\"0.55\"/>\n"
    @"      <stop offset=\"14%\" stop-color=\"#FFF6E0\" stop-opacity=\"0.0\"/>\n"
    @"      <stop offset=\"86%\" stop-color=\"#5C3811\" stop-opacity=\"0.0\"/>\n"
    @"      <stop offset=\"100%\" stop-color=\"#5C3811\" stop-opacity=\"0.38\"/>\n"
    @"    </linearGradient>\n"
    @"  </defs>\n"
    @"  <rect x=\"0\" y=\"0\" width=\"1024\" height=\"1024\" rx=\"220\" ry=\"220\" fill=\"url(#woodBase)\"/>\n"
    @"  <g opacity=\"0.20\" fill=\"none\" stroke=\"#8A5820\" stroke-linecap=\"round\">\n"
    @"    <path d=\"M -20 110 C 260 92, 680 128, 1044 104\" stroke-width=\"14\"/>\n"
    @"    <path d=\"M -20 190 C 310 212, 640 176, 1044 198\" stroke-width=\"9\"/>\n"
    @"    <path d=\"M -20 275 C 240 258, 720 294, 1044 268\" stroke-width=\"16\"/>\n"
    @"    <path d=\"M -20 365 C 330 385, 690 348, 1044 372\" stroke-width=\"10\"/>\n"
    @"    <path d=\"M -20 462 C 270 442, 740 482, 1044 456\" stroke-width=\"18\"/>\n"
    @"    <path d=\"M -20 558 C 300 578, 660 540, 1044 566\" stroke-width=\"11\"/>\n"
    @"    <path d=\"M -20 655 C 220 638, 730 676, 1044 648\" stroke-width=\"15\"/>\n"
    @"    <path d=\"M -20 748 C 340 768, 650 732, 1044 756\" stroke-width=\"10\"/>\n"
    @"    <path d=\"M -20 842 C 280 822, 700 860, 1044 836\" stroke-width=\"16\"/>\n"
    @"    <path d=\"M -20 928 C 310 946, 680 912, 1044 934\" stroke-width=\"12\"/>\n"
    @"  </g>\n"
    @"  <rect x=\"0\" y=\"0\" width=\"1024\" height=\"1024\" rx=\"220\" ry=\"220\" fill=\"url(#woodBevel)\"/>\n"
    @"</svg>\n";
}

static NSString *roundedLayerSVG(void) {
    return
    @"<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 1024 1024\" width=\"1024\" height=\"1024\">\n"
    @"  <defs>\n"
    @"    <linearGradient id=\"dishFill\" x1=\"0\" y1=\"0\" x2=\"1\" y2=\"1\">\n"
    @"      <stop offset=\"0%\" stop-color=\"#FFF4DA\" stop-opacity=\"0.55\"/>\n"
    @"      <stop offset=\"55%\" stop-color=\"#F1D29B\" stop-opacity=\"0.38\"/>\n"
    @"      <stop offset=\"100%\" stop-color=\"#D4A45B\" stop-opacity=\"0.48\"/>\n"
    @"    </linearGradient>\n"
    @"    <linearGradient id=\"dishRim\" x1=\"0\" y1=\"0\" x2=\"1\" y2=\"1\">\n"
    @"      <stop offset=\"0%\" stop-color=\"#FFFFFF\" stop-opacity=\"0.78\"/>\n"
    @"      <stop offset=\"50%\" stop-color=\"#F4DCA8\" stop-opacity=\"0.28\"/>\n"
    @"      <stop offset=\"100%\" stop-color=\"#7B4B16\" stop-opacity=\"0.52\"/>\n"
    @"    </linearGradient>\n"
    @"  </defs>\n"
    @"  <rect x=\"88\" y=\"88\" width=\"848\" height=\"848\" rx=\"168\" ry=\"168\" fill=\"url(#dishFill)\" stroke=\"url(#dishRim)\" stroke-width=\"14\"/>\n"
    @"</svg>\n";
}

static NSString *letterSVG(NSString *letter, int points) {
    NSString *mainPath = svgPathForSystemFontString(letter, 570.0, (points > 0 ? 488.0 : 512.0), (points > 0 ? 492.0 : 512.0));
    NSString *ptsElem = @"";
    if (points > 0) {
        NSString *ptsStr = [NSString stringWithFormat:@"%d", points];
        NSString *ptsPath = svgPathForSystemFontString(ptsStr, 150.0, (points >= 10 ? 790.0 : 810.0), 806.0);
        ptsElem = [NSString stringWithFormat:@"  <path d=\"%@\" fill=\"#4A2A10\"/>\n", ptsPath];
    }
    return [NSString stringWithFormat:
            @"<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 1024 1024\" width=\"1024\" height=\"1024\">\n"
            @"  <defs>\n"
            @"    <linearGradient id=\"inkGrad\" x1=\"0\" y1=\"0\" x2=\"0\" y2=\"1\">\n"
            @"      <stop offset=\"0%%\" stop-color=\"#3D220D\"/>\n"
            @"      <stop offset=\"100%%\" stop-color=\"#1E0E04\"/>\n"
            @"    </linearGradient>\n"
            @"  </defs>\n"
            @"  <path d=\"%@\" fill=\"url(#inkGrad)\"/>\n"
            @"%@"
            @"</svg>\n",
            mainPath, ptsElem];
}

static void writeIconBundle(NSString *bundleDir, NSString *letterFile, NSString *letterName) {
    NSFileManager *fm = [NSFileManager defaultManager];
    NSString *assetsDir = [bundleDir stringByAppendingPathComponent:@"Assets"];
    [fm createDirectoryAtPath:assetsDir withIntermediateDirectories:YES attributes:nil error:NULL];

    NSDictionary *iconJSON = @{
        @"fill": @{
            @"linear-gradient": @[
                @"display-p3:0.933,0.824,0.604,1.000",
                @"display-p3:0.788,0.592,0.322,1.000"
            ],
            @"orientation": @{
                @"start": @{ @"x": @0.2, @"y": @0.0 },
                @"stop":  @{ @"x": @0.8, @"y": @1.0 }
            }
        },
        @"groups": @[
            @{
                @"name": @"Letter",
                @"shadow": @{ @"kind": @"neutral", @"opacity": @0.55 },
                @"layers": @[
                    @{ @"image-name": letterFile, @"name": letterName, @"glass": @NO }
                ]
            },
            @{
                @"name": @"RoundedFrame",
                @"shadow": @{ @"kind": @"neutral", @"opacity": @0.45 },
                @"translucency": @{ @"enabled": @YES, @"value": @0.45 },
                @"layers": @[
                    @{ @"image-name": @"RoundedFrame.svg", @"name": @"RoundedFrame", @"glass": @YES }
                ]
            },
            @{
                @"name": @"WoodBase",
                @"shadow": @{ @"kind": @"neutral", @"opacity": @0.20 },
                @"layers": @[
                    @{ @"image-name": @"WoodTile.svg", @"name": @"WoodTile", @"glass": @NO }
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
        NSString *resDir = (argc > 1)
            ? [NSString stringWithUTF8String:argv[1]]
            : @"Resources";
        NSFileManager *fm = [NSFileManager defaultManager];
        [fm createDirectoryAtPath:resDir withIntermediateDirectories:YES attributes:nil error:NULL];

        /* Standard English Scrabble letter point values A..Z */
        static const int kPoints[26] = {
            1, 3, 3, 2, 1, 4, 2, 4, 1, 8, 5, 1, 3,
            1, 1, 3, 10, 1, 1, 1, 1, 4, 4, 8, 4, 10
        };

        NSString *wood = woodSVG();
        NSString *frame = roundedLayerSVG();

        for (int i = 0; i < 26; i++) {
            NSString *ch = [NSString stringWithFormat:@"%c", 'A' + i];
            NSString *bundleDir = [resDir stringByAppendingPathComponent:[NSString stringWithFormat:@"Tile%@.icon", ch]];
            NSString *assetsDir = [bundleDir stringByAppendingPathComponent:@"Assets"];
            [fm createDirectoryAtPath:assetsDir withIntermediateDirectories:YES attributes:nil error:NULL];

            NSString *lFile = [NSString stringWithFormat:@"Letter%@.svg", ch];
            [wood writeToFile:[assetsDir stringByAppendingPathComponent:@"WoodTile.svg"] atomically:YES encoding:NSUTF8StringEncoding error:NULL];
            [frame writeToFile:[assetsDir stringByAppendingPathComponent:@"RoundedFrame.svg"] atomically:YES encoding:NSUTF8StringEncoding error:NULL];
            [letterSVG(ch, kPoints[i]) writeToFile:[assetsDir stringByAppendingPathComponent:lFile] atomically:YES encoding:NSUTF8StringEncoding error:NULL];
            writeIconBundle(bundleDir, lFile, [NSString stringWithFormat:@"Letter%@", ch]);
        }

        for (int d = 0; d < 10; d++) {
            NSString *ch = [NSString stringWithFormat:@"%d", d];
            NSString *bundleDir = [resDir stringByAppendingPathComponent:[NSString stringWithFormat:@"Tile%@.icon", ch]];
            NSString *assetsDir = [bundleDir stringByAppendingPathComponent:@"Assets"];
            [fm createDirectoryAtPath:assetsDir withIntermediateDirectories:YES attributes:nil error:NULL];

            NSString *lFile = [NSString stringWithFormat:@"Digit%@.svg", ch];
            [wood writeToFile:[assetsDir stringByAppendingPathComponent:@"WoodTile.svg"] atomically:YES encoding:NSUTF8StringEncoding error:NULL];
            [frame writeToFile:[assetsDir stringByAppendingPathComponent:@"RoundedFrame.svg"] atomically:YES encoding:NSUTF8StringEncoding error:NULL];
            [letterSVG(ch, 0) writeToFile:[assetsDir stringByAppendingPathComponent:lFile] atomically:YES encoding:NSUTF8StringEncoding error:NULL];
            writeIconBundle(bundleDir, lFile, [NSString stringWithFormat:@"Digit%@", ch]);
        }

        /* Also create AppIcon.icon ("S" Scrabble app icon) */
        NSString *appDir = [resDir stringByAppendingPathComponent:@"AppIcon.icon"];
        NSString *appAssets = [appDir stringByAppendingPathComponent:@"Assets"];
        [fm createDirectoryAtPath:appAssets withIntermediateDirectories:YES attributes:nil error:NULL];
        [wood writeToFile:[appAssets stringByAppendingPathComponent:@"WoodTile.svg"] atomically:YES encoding:NSUTF8StringEncoding error:NULL];
        [frame writeToFile:[appAssets stringByAppendingPathComponent:@"RoundedFrame.svg"] atomically:YES encoding:NSUTF8StringEncoding error:NULL];
        [letterSVG(@"S", 1) writeToFile:[appAssets stringByAppendingPathComponent:@"LetterS.svg"] atomically:YES encoding:NSUTF8StringEncoding error:NULL];
        writeIconBundle(appDir, @"LetterS.svg", @"LetterS");

        printf("Generated 37 Liquid Glass .icon bundles (AppIcon.icon + TileA..Z + Tile0..9) in %s\n", [resDir UTF8String]);
    }
    return 0;
}
