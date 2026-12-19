/*
 * Draws the Xmas 2026 DMG background: a winter snow landscape (sky with moon, distant mountains,
 * hills with small firs, a snowfield and falling snow) plus:
 *   - a large Christmas tree on the left, about 1/3 cut off by the window edge
 *     (garland lights, red/gold baubles, German straw stars, gold star on top)
 *   - German-style presents under the tree (kraft paper + red/white baker's twine + fir sprig,
 *     red with white dots, green with red ribbon)
 *   - a small wooden sled carrying a present, candy canes and Zimtsterne scattered in the snow
 *
 * Everything is placed in window points (1 px = 1 pt, top-left origin) inside the visible DMG
 * window (WIN_W x WIN_H, must match build_2027_dmg.m) and kept clear of the tile positions.
 * The landscape covers the whole 3400x2200 image (Finder does not tile backgrounds).
 * Keep everything above y ~ 712: a Finder path bar (user setting) covers the bottom ~28 pt.
 *
 * Usage: generate_xmas_bg <out.png>
 */
#import <Cocoa/Cocoa.h>
#import <CoreText/CoreText.h>
#include <math.h>

#define WIN_W 1160
#define WIN_H 744

static CGContextRef C;
/* signature box (window points): where the FABIAN tiles were, right of the sled */
#define SIG_X 676.0
#define SIG_Y 212.0
#define SIG_W 360.0
#define SIG_ROT 9.0      /* degrees clockwise */

static CGColorRef rgba(double r, double g, double b, double a) {
    return CGColorCreateSRGB(r, g, b, a);
}
static double frand(void) { return drand48(); }
static double rr(double lo, double hi) { return lo + (hi - lo) * frand(); }

/* Shadow offsets are in device space (y up), so a drop "down" on screen is a negative y. */
static void dropShadow(double blur, double dy, double alpha) {
    CGColorRef c = rgba(0.10, 0.16, 0.28, alpha);
    CGContextSetShadowWithColor(C, CGSizeMake(0, -dy), blur, c);
    CGColorRelease(c);
}

static void fillPath(CGPathRef p, CGColorRef col) {
    CGContextAddPath(C, p);
    CGContextSetFillColorWithColor(C, col);
    CGContextFillPath(C);
}

static void linearFill(CGPathRef p, CGPoint a, CGPoint b, NSArray *colors) {
    CGContextSaveGState(C);
    CGContextAddPath(C, p);
    CGContextClip(C);
    CGColorSpaceRef cs = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    CGGradientRef g = CGGradientCreateWithColors(cs, (__bridge CFArrayRef)colors, NULL);
    CGContextDrawLinearGradient(C, g, a, b, kCGGradientDrawsBeforeStartLocation | kCGGradientDrawsAfterEndLocation);
    CGGradientRelease(g);
    CGColorSpaceRelease(cs);
    CGContextRestoreGState(C);
}

static NSArray *cols(CGColorRef c1, CGColorRef c2) {
    NSArray *a = @[(__bridge id)c1, (__bridge id)c2];
    CGColorRelease(c1); CGColorRelease(c2);
    return a;
}

/* ---------- snow landscape ---------- */
#define DRAW_W 3400.0
#define DRAW_H 2200.0

/* top edge of the foreground snowfield (window points, y down) */
static double groundY(double x) {
    return 292 + 16 * sin(x / 190.0 + 0.6) + 10 * sin(x / 83.0 + 2.1) + 6 * sin(x / 41.0);
}
static double hillY(double x) {
    return 246 + 20 * sin(x / 260.0 + 1.7) + 9 * sin(x / 97.0 + 0.4);
}
static double mountainY(double x) {
    /* jagged-but-soft ridge: sum of sines, then a few sharper peaks */
    double y = 214 + 26 * sin(x / 210.0 + 0.3) + 14 * sin(x / 71.0 + 1.3) + 6 * sin(x / 29.0);
    double peak = fabs(sin(x / 330.0 + 0.9));
    return y - 38 * pow(peak, 6);
}

static CGPathRef bandPath(double (*f)(double), double bottom) {
    CGMutablePathRef p = CGPathCreateMutable();
    CGPathMoveToPoint(p, NULL, -10, bottom);
    for (double x = -10; x <= DRAW_W + 10; x += 4) CGPathAddLineToPoint(p, NULL, x, f(x));
    CGPathAddLineToPoint(p, NULL, DRAW_W + 10, bottom);
    CGPathCloseSubpath(p);
    return p;
}

static void strokeRidge(double (*f)(double), CGColorRef col, double width) {
    CGMutablePathRef p = CGPathCreateMutable();
    CGPathMoveToPoint(p, NULL, -10, f(-10));
    for (double x = -10; x <= DRAW_W + 10; x += 4) CGPathAddLineToPoint(p, NULL, x, f(x));
    CGContextSaveGState(C);
    CGContextAddPath(C, p);
    CGContextSetStrokeColorWithColor(C, col);
    CGContextSetLineWidth(C, width);
    CGContextStrokePath(C);
    CGContextRestoreGState(C);
    CGPathRelease(p);
    CGColorRelease(col);
}

static void distantFir(double x, double base, double h) {
    double w = h * 0.42;
    CGMutablePathRef p = CGPathCreateMutable();
    CGPathMoveToPoint(p, NULL, x, base - h);
    for (int i = 0; i < 3; i++) {   /* three stacked tiers, drawn as one zig-zag outline */
        double t = (i + 1) / 3.0;
        CGPathAddLineToPoint(p, NULL, x + w * t, base - h + h * t * 0.98);
        if (i < 2) CGPathAddLineToPoint(p, NULL, x + w * t * 0.45, base - h + h * t * 0.98);
    }
    CGPathAddLineToPoint(p, NULL, x - w, base);
    for (int i = 1; i >= 0; i--) {
        double t = (i + 1) / 3.0;
        CGPathAddLineToPoint(p, NULL, x - w * t * 0.45, base - h + h * t * 0.98);
        CGPathAddLineToPoint(p, NULL, x - w * t, base - h + h * t * 0.98);
    }
    CGPathCloseSubpath(p);
    CGColorRef c = rgba(0.30, 0.43, 0.50, 0.85);
    fillPath(p, c);
    CGColorRelease(c);
    CGPathRelease(p);
    /* snow on the tips */
    CGColorRef sn = rgba(0.95, 0.97, 1.0, 0.85);
    CGContextSetFillColorWithColor(C, sn);
    CGColorRelease(sn);
    CGContextFillEllipseInRect(C, CGRectMake(x - w * 0.18, base - h - 1, w * 0.36, h * 0.16));
}

static void drawLandscape(void) {
    /* sky */
    CGMutablePathRef sky = CGPathCreateMutable();
    CGPathAddRect(sky, NULL, CGRectMake(0, 0, DRAW_W, DRAW_H));
    CGColorRef s1 = rgba(0.30, 0.44, 0.66, 1), s2 = rgba(0.62, 0.74, 0.88, 1), s3 = rgba(0.86, 0.91, 0.97, 1);
    linearFill(sky, CGPointMake(0, 0), CGPointMake(0, 300), @[(__bridge id)s1, (__bridge id)s2, (__bridge id)s3]);
    CGColorRelease(s1); CGColorRelease(s2); CGColorRelease(s3);
    CGPathRelease(sky);

    /* moon with a soft halo, between the "HAPPY" and "2027!" rows' top edge and the window top */
    {
        CGColorSpaceRef cs = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
        CGColorRef h1 = rgba(1, 1, 0.95, 0.45), h2 = rgba(1, 1, 0.95, 0);
        CGGradientRef g = CGGradientCreateWithColors(cs, (__bridge CFArrayRef)@[(__bridge id)h1, (__bridge id)h2], NULL);
        CGContextDrawRadialGradient(C, g, CGPointMake(300, 46), 0, CGPointMake(300, 46), 70, 0);
        CGGradientRelease(g); CGColorRelease(h1); CGColorRelease(h2); CGColorSpaceRelease(cs);
        CGColorRef m = rgba(1.0, 0.99, 0.92, 1);
        CGContextSetFillColorWithColor(C, m);
        CGColorRelease(m);
        CGContextFillEllipseInRect(C, CGRectMake(300 - 19, 46 - 19, 38, 38));
    }
    /* a few faint stars high in the sky */
    for (int i = 0; i < 420; i++) {
        double x = rr(0, DRAW_W), y = rr(0, 170), r = rr(0.6, 1.4);
        CGColorRef c = rgba(1, 1, 1, rr(0.25, 0.7) * (1 - y / 200));
        CGContextSetFillColorWithColor(C, c);
        CGColorRelease(c);
        CGContextFillEllipseInRect(C, CGRectMake(x - r, y - r, 2 * r, 2 * r));
    }

    /* distant mountains */
    CGPathRef mt = bandPath(mountainY, DRAW_H);
    linearFill(mt, CGPointMake(0, 160), CGPointMake(0, 260),
               cols(rgba(0.93, 0.95, 0.99, 1), rgba(0.70, 0.78, 0.89, 1)));
    CGPathRelease(mt);
    strokeRidge(mountainY, rgba(1, 1, 1, 0.7), 1.5);

    /* hills with a row of small firs */
    CGPathRef hl = bandPath(hillY, DRAW_H);
    linearFill(hl, CGPointMake(0, 225), CGPointMake(0, 300),
               cols(rgba(0.96, 0.97, 1.0, 1), rgba(0.80, 0.86, 0.94, 1)));
    CGPathRelease(hl);
    for (double x = rr(0, 30); x < DRAW_W; x += rr(14, 46)) {
        if (frand() < 0.25) { x += rr(30, 120); continue; }   /* gaps between groves */
        distantFir(x, hillY(x) + rr(2, 8), rr(14, 30));
    }

    /* foreground snowfield */
    CGPathRef gr = bandPath(groundY, DRAW_H);
    linearFill(gr, CGPointMake(0, 270), CGPointMake(0, 700),
               cols(rgba(0.99, 0.995, 1.0, 1), rgba(0.90, 0.93, 0.98, 1)));
    CGPathRelease(gr);
    strokeRidge(groundY, rgba(0.62, 0.72, 0.86, 0.45), 2.0);

    /* soft blue drifts and sparkle in the snow */
    for (int i = 0; i < 160; i++) {
        double x = rr(-100, DRAW_W), y = rr(330, DRAW_H), w = rr(180, 520), h = w * rr(0.06, 0.12);
        CGColorRef c = rgba(0.62, 0.72, 0.88, rr(0.06, 0.12));
        CGContextSetFillColorWithColor(C, c);
        CGColorRelease(c);
        CGContextFillEllipseInRect(C, CGRectMake(x, y, w, h));
    }
    for (int i = 0; i < 2600; i++) {
        double x = rr(0, DRAW_W), y = rr(300, DRAW_H);
        if (y < groundY(x) + 6) continue;
        CGColorRef c = frand() < 0.5 ? rgba(1, 1, 1, 0.9) : rgba(0.66, 0.76, 0.92, 0.55);
        CGContextSetFillColorWithColor(C, c);
        CGColorRelease(c);
        CGContextFillEllipseInRect(C, CGRectMake(x, y, 1.6, 1.6));
    }
}

/* falling snow over everything (skips the hint text so it stays readable) */
static void drawSnowfall(CGRect keepClear) {
    for (int i = 0; i < 3600; i++) {
        double x = rr(0, DRAW_W), y = rr(0, DRAW_H), r = rr(0.9, 3.2);
        if (CGRectContainsPoint(keepClear, CGPointMake(x, y))) continue;
        CGColorRef c = rgba(1, 1, 1, rr(0.55, 0.95));
        CGContextSetFillColorWithColor(C, c);
        CGColorRelease(c);
        CGContextFillEllipseInRect(C, CGRectMake(x - r, y - r, 2 * r, 2 * r));
    }
}

/* ---------- tree ---------- */

static CGPathRef tierPath(double cx, double top, double bot, double w) {
    CGMutablePathRef p = CGPathCreateMutable();
    double h = bot - top;
    CGPathMoveToPoint(p, NULL, cx, top);
    CGPathAddCurveToPoint(p, NULL, cx - w * 0.30, top + h * 0.40, cx - w * 0.78, bot - h * 0.18, cx - w, bot);
    int n = (int)fmax(4, round(2 * w / 34.0));
    double step = 2 * w / n;
    for (int i = 0; i < n; i++) {
        double x0 = cx - w + i * step, x1 = x0 + step;
        double sag = 10 + 6 * sin(i * 1.7);
        CGPathAddQuadCurveToPoint(p, NULL, (x0 + x1) / 2, bot + sag, x1, bot - (i == n - 1 ? 0 : 3));
    }
    CGPathAddCurveToPoint(p, NULL, cx + w * 0.78, bot - h * 0.18, cx + w * 0.30, top + h * 0.40, cx, top);
    CGPathCloseSubpath(p);
    return p;
}

static void drawTier(double cx, double top, double bot, double w) {
    CGPathRef p = tierPath(cx, top, bot, w);
    CGContextSaveGState(C);
    dropShadow(14, 8, 0.45);
    CGColorRef base = rgba(0.10, 0.33, 0.18, 1);
    fillPath(p, base);
    CGColorRelease(base);
    CGContextRestoreGState(C);

    linearFill(p, CGPointMake(cx - w, top), CGPointMake(cx + w * 0.6, bot),
               cols(rgba(0.22, 0.52, 0.27, 1), rgba(0.05, 0.22, 0.12, 1)));

    /* needles */
    CGContextSaveGState(C);
    CGContextAddPath(C, p);
    CGContextClip(C);
    CGContextSetLineCap(C, kCGLineCapRound);
    int count = (int)(w * (bot - top) / 30);
    for (int i = 0; i < count; i++) {
        double x = rr(cx - w, cx + w), y = rr(top, bot + 16);
        double rel = (x - cx) / w;                       /* -1 .. 1 across the tier */
        double ang = atan2(0.55 + rr(-0.25, 0.25), rel * 1.1 + rr(-0.35, 0.35));
        double len = rr(5, 10);
        BOOL light = frand() < 0.5;
        CGColorRef c = light ? rgba(0.42, 0.70, 0.40, rr(0.22, 0.45)) : rgba(0.02, 0.14, 0.07, rr(0.22, 0.42));
        CGContextSetStrokeColorWithColor(C, c);
        CGColorRelease(c);
        CGContextSetLineWidth(C, rr(1.1, 1.9));
        CGContextMoveToPoint(C, x, y);
        CGContextAddQuadCurveToPoint(C, x + cos(ang) * len * 0.5, y + sin(ang) * len * 0.3,
                                     x + cos(ang) * len, y + sin(ang) * len);
        CGContextStrokePath(C);
    }
    /* light catching the top of the tier */
    CGColorRef t1 = rgba(0.55, 0.80, 0.45, 0.22), t2 = rgba(0.55, 0.80, 0.45, 0);
    linearFill(p, CGPointMake(0, top), CGPointMake(0, top + (bot - top) * 0.45), cols(t1, t2));
    /* soft shade toward the right/back */
    CGColorRef s1 = rgba(0, 0.05, 0.02, 0), s2 = rgba(0, 0.05, 0.02, 0.35);
    linearFill(p, CGPointMake(cx - w * 0.2, 0), CGPointMake(cx + w, 0), cols(s1, s2));
    CGContextRestoreGState(C);
    CGPathRelease(p);
}

static void bauble(double x, double y, double r, double R, double G, double B) {
    CGContextSaveGState(C);
    dropShadow(4, 2, 0.45);
    CGMutablePathRef p = CGPathCreateMutable();
    CGPathAddEllipseInRect(p, NULL, CGRectMake(x - r, y - r, 2 * r, 2 * r));
    CGColorRef c = rgba(R, G, B, 1);
    fillPath(p, c);
    CGColorRelease(c);
    CGContextRestoreGState(C);

    CGContextSaveGState(C);
    CGContextAddPath(C, p);
    CGContextClip(C);
    CGColorSpaceRef cs = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    NSArray *gc = @[(__bridge_transfer id)rgba(fmin(1, R + 0.35), fmin(1, G + 0.35), fmin(1, B + 0.35), 1),
                    (__bridge_transfer id)rgba(R, G, B, 1),
                    (__bridge_transfer id)rgba(R * 0.45, G * 0.45, B * 0.45, 1)];
    CGFloat locs[3] = {0, 0.45, 1};
    CGGradientRef g = CGGradientCreateWithColors(cs, (__bridge CFArrayRef)gc, locs);
    CGContextDrawRadialGradient(C, g, CGPointMake(x - r * 0.35, y - r * 0.4), 0, CGPointMake(x, y), r * 1.05, 0);
    CGGradientRelease(g);
    CGColorSpaceRelease(cs);
    CGColorRef hi = rgba(1, 1, 1, 0.85);
    CGContextSetFillColorWithColor(C, hi);
    CGColorRelease(hi);
    CGContextFillEllipseInRect(C, CGRectMake(x - r * 0.55, y - r * 0.62, r * 0.38, r * 0.28));
    CGContextRestoreGState(C);
    /* cap */
    CGColorRef cap = rgba(0.85, 0.70, 0.35, 1);
    CGContextSetFillColorWithColor(C, cap);
    CGColorRelease(cap);
    CGContextFillRect(C, CGRectMake(x - r * 0.28, y - r - 3, r * 0.56, 4));
    CGPathRelease(p);
}

static CGPathRef starPath(double cx, double cy, double R, double r, int points, double rot) {
    CGMutablePathRef p = CGPathCreateMutable();
    for (int i = 0; i < points * 2; i++) {
        double rad = (i % 2 == 0) ? R : r;
        double a = rot - M_PI / 2 + i * M_PI / points;
        double x = cx + cos(a) * rad, y = cy + sin(a) * rad;
        if (i == 0) CGPathMoveToPoint(p, NULL, x, y); else CGPathAddLineToPoint(p, NULL, x, y);
    }
    CGPathCloseSubpath(p);
    return p;
}

/* German straw star (Strohstern): 8 thin straw spokes with a red thread knot */
static void strawStar(double x, double y, double r) {
    CGContextSaveGState(C);
    dropShadow(2, 1.5, 0.4);
    CGContextSetLineCap(C, kCGLineCapRound);
    for (int i = 0; i < 8; i++) {
        double a = i * M_PI / 4 + M_PI / 8;
        double len = (i % 2 == 0) ? r : r * 0.72;
        CGColorRef c = rgba(0.98, 0.86, 0.52, 1);
        CGContextSetStrokeColorWithColor(C, c);
        CGColorRelease(c);
        CGContextSetLineWidth(C, 2.6);
        CGContextMoveToPoint(C, x - cos(a) * len, y - sin(a) * len);
        CGContextAddLineToPoint(C, x + cos(a) * len, y + sin(a) * len);
        CGContextStrokePath(C);
    }
    CGContextRestoreGState(C);
    CGColorRef red = rgba(0.75, 0.08, 0.10, 1);
    CGContextSetFillColorWithColor(C, red);
    CGColorRelease(red);
    CGContextFillEllipseInRect(C, CGRectMake(x - 2.6, y - 2.6, 5.2, 5.2));
}

static void fairyLight(double x, double y) {
    CGColorSpaceRef cs = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    NSArray *gc = @[(__bridge_transfer id)rgba(1, 0.93, 0.62, 0.75), (__bridge_transfer id)rgba(1, 0.85, 0.40, 0)];
    CGGradientRef g = CGGradientCreateWithColors(cs, (__bridge CFArrayRef)gc, NULL);
    CGContextDrawRadialGradient(C, g, CGPointMake(x, y), 0, CGPointMake(x, y), 11, 0);
    CGGradientRelease(g);
    CGColorSpaceRelease(cs);
    CGColorRef c = rgba(1, 0.98, 0.85, 1);
    CGContextSetFillColorWithColor(C, c);
    CGColorRelease(c);
    CGContextFillEllipseInRect(C, CGRectMake(x - 2.4, y - 2.4, 4.8, 4.8));
}

static void drawTree(void) {
    const double cx = 82;           /* tree is 490 wide: ~163 pt (1/3) are cut off by x = 0 */
    struct { double top, bot, w; } tiers[5] = {
        { 330, 588, 245 }, { 250, 488, 205 }, { 175, 390, 165 }, { 110, 292, 122 }, { 62, 196, 80 }
    };

    /* shadow on the snow + trunk */
    CGColorRef sh = rgba(0.30, 0.40, 0.58, 0.26);
    CGContextSetFillColorWithColor(C, sh);
    CGColorRelease(sh);
    CGContextFillEllipseInRect(C, CGRectMake(cx - 230, 585, 460, 46));
    CGMutablePathRef trunk = CGPathCreateMutable();
    CGPathAddRect(trunk, NULL, CGRectMake(cx - 20, 570, 40, 45));
    linearFill(trunk, CGPointMake(cx - 20, 0), CGPointMake(cx + 20, 0),
               cols(rgba(0.45, 0.28, 0.14, 1), rgba(0.25, 0.14, 0.06, 1)));
    CGPathRelease(trunk);

    for (int i = 0; i < 5; i++) drawTier(cx, tiers[i].top, tiers[i].bot, tiers[i].w);

    /* garland lights: a sagging arc across each tier */
    for (int i = 0; i < 5; i++) {
        double y0 = tiers[i].top + (tiers[i].bot - tiers[i].top) * 0.62;
        double half = tiers[i].w * 0.78;
        for (double t = 0; t <= 1.0001; t += 1.0 / (half / 13)) {
            double x = cx - half + 2 * half * t;
            double y = y0 + 22 * sin(M_PI * t) - 10 * t;
            fairyLight(x, y);
        }
    }

    /* baubles + straw stars */
    struct { double x, y, r; int kind; } orn[] = {
        { 40, 160, 9, 0 },  { 120, 175, 10, 1 }, { 60, 262, 11, 2 }, { 160, 268, 11, 0 },
        { 5, 360, 12, 1 },  { 110, 345, 12, 0 }, { 205, 370, 11, 2 }, { 70, 450, 13, 0 },
        { 175, 462, 12, 1 }, { 255, 470, 11, 0 }, { 20, 545, 13, 2 }, { 130, 555, 13, 0 },
        { 230, 560, 12, 1 }, { 300, 572, 10, 0 }, { 85, 115, 8, 2 }, { -20, 470, 12, 0 }
    };
    for (unsigned i = 0; i < sizeof(orn) / sizeof(orn[0]); i++) {
        if (orn[i].kind == 0) bauble(orn[i].x, orn[i].y, orn[i].r, 0.80, 0.06, 0.09);
        else if (orn[i].kind == 1) bauble(orn[i].x, orn[i].y, orn[i].r, 0.88, 0.66, 0.22);
        else strawStar(orn[i].x, orn[i].y, orn[i].r + 4);
    }

    /* gold star on top */
    CGPathRef st = starPath(cx, 50, 34, 14, 5, 0);
    CGContextSaveGState(C);
    CGColorSpaceRef cs = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    NSArray *glow = @[(__bridge_transfer id)rgba(1, 0.9, 0.5, 0.55), (__bridge_transfer id)rgba(1, 0.9, 0.5, 0)];
    CGGradientRef gg = CGGradientCreateWithColors(cs, (__bridge CFArrayRef)glow, NULL);
    CGContextDrawRadialGradient(C, gg, CGPointMake(cx, 52), 0, CGPointMake(cx, 52), 60, 0);
    CGGradientRelease(gg);
    CGColorSpaceRelease(cs);
    dropShadow(5, 3, 0.4);
    CGColorRef gold = rgba(0.95, 0.75, 0.25, 1);
    fillPath(st, gold);
    CGColorRelease(gold);
    CGContextRestoreGState(C);
    linearFill(st, CGPointMake(cx - 30, 20), CGPointMake(cx + 30, 80),
               cols(rgba(1, 0.93, 0.6, 1), rgba(0.80, 0.55, 0.12, 1)));
    CGPathRelease(st);
}

/* ---------- presents ---------- */

typedef enum { KRAFT, RED_DOTS, GREEN, GOLD } BoxStyle;

static void twineLine(double x0, double y0, double x1, double y1) {
    CGContextSetLineCap(C, kCGLineCapButt);
    CGColorRef w = rgba(0.98, 0.97, 0.94, 1);
    CGContextSetStrokeColorWithColor(C, w);
    CGColorRelease(w);
    CGContextSetLineWidth(C, 3.2);
    CGContextMoveToPoint(C, x0, y0); CGContextAddLineToPoint(C, x1, y1); CGContextStrokePath(C);
    CGColorRef r = rgba(0.78, 0.10, 0.12, 1);
    CGContextSetStrokeColorWithColor(C, r);
    CGColorRelease(r);
    CGFloat dash[2] = {3.5, 3.5};
    CGContextSetLineDash(C, 0, dash, 2);
    CGContextMoveToPoint(C, x0, y0); CGContextAddLineToPoint(C, x1, y1); CGContextStrokePath(C);
    CGContextSetLineDash(C, 0, NULL, 0);
}

static void firSprig(double x, double y, double s) {
    CGContextSetLineCap(C, kCGLineCapRound);
    for (int k = -1; k <= 1; k++) {
        double a = -M_PI / 2 + k * 0.6;
        double ex = x + cos(a) * 18 * s, ey = y + sin(a) * 18 * s;
        CGColorRef stem = rgba(0.30, 0.22, 0.12, 1);
        CGContextSetStrokeColorWithColor(C, stem);
        CGColorRelease(stem);
        CGContextSetLineWidth(C, 1.2);
        CGContextMoveToPoint(C, x, y); CGContextAddLineToPoint(C, ex, ey); CGContextStrokePath(C);
        for (double t = 0.15; t <= 1.0; t += 0.14) {
            double px = x + (ex - x) * t, py = y + (ey - y) * t;
            for (int side = -1; side <= 1; side += 2) {
                double na = a + side * 0.9;
                CGColorRef g = rgba(0.12, 0.42, 0.22, 1);
                CGContextSetStrokeColorWithColor(C, g);
                CGColorRelease(g);
                CGContextSetLineWidth(C, 1.6);
                CGContextMoveToPoint(C, px, py);
                CGContextAddLineToPoint(C, px + cos(na) * 5 * s, py + sin(na) * 5 * s);
                CGContextStrokePath(C);
            }
        }
    }
}

static void bow(double x, double y, double s, CGColorRef c) {
    CGContextSaveGState(C);
    dropShadow(2, 1.5, 0.35);
    CGContextSetFillColorWithColor(C, c);
    CGMutablePathRef p = CGPathCreateMutable();
    CGPathMoveToPoint(p, NULL, x, y);
    CGPathAddCurveToPoint(p, NULL, x - 18 * s, y - 16 * s, x - 22 * s, y + 4 * s, x, y);
    CGPathMoveToPoint(p, NULL, x, y);
    CGPathAddCurveToPoint(p, NULL, x + 18 * s, y - 16 * s, x + 22 * s, y + 4 * s, x, y);
    CGContextAddPath(C, p);
    CGContextFillPath(C);
    CGPathRelease(p);
    CGContextFillEllipseInRect(C, CGRectMake(x - 4 * s, y - 4 * s, 8 * s, 8 * s));
    CGContextRestoreGState(C);
}

/* x,bottom = bottom-left of the front face */
static void present(double x, double bottom, double w, double h, BoxStyle style) {
    double lidH = fmax(8, h * 0.18), depth = fmin(14, w * 0.14);
    double top = bottom - h;
    CGColorRef body1, body2, ribbon;
    switch (style) {
        case KRAFT:    body1 = rgba(0.80, 0.63, 0.42, 1); body2 = rgba(0.62, 0.45, 0.27, 1); ribbon = NULL; break;
        case RED_DOTS: body1 = rgba(0.82, 0.12, 0.14, 1); body2 = rgba(0.56, 0.05, 0.08, 1); ribbon = rgba(0.93, 0.78, 0.36, 1); break;
        case GREEN:    body1 = rgba(0.16, 0.45, 0.28, 1); body2 = rgba(0.07, 0.28, 0.16, 1); ribbon = rgba(0.80, 0.10, 0.12, 1); break;
        default:       body1 = rgba(0.95, 0.80, 0.42, 1); body2 = rgba(0.75, 0.55, 0.20, 1); ribbon = rgba(0.75, 0.08, 0.10, 1); break;
    }
    /* side face (depth, top-right) */
    CGMutablePathRef side = CGPathCreateMutable();
    CGPathMoveToPoint(side, NULL, x + w, bottom);
    CGPathAddLineToPoint(side, NULL, x + w + depth, bottom - depth * 0.6);
    CGPathAddLineToPoint(side, NULL, x + w + depth, top - depth * 0.6);
    CGPathAddLineToPoint(side, NULL, x + w, top);
    CGPathCloseSubpath(side);
    CGContextSaveGState(C);
    dropShadow(10, 6, 0.45);
    fillPath(side, body2);
    CGMutablePathRef front = CGPathCreateMutable();
    CGPathAddRect(front, NULL, CGRectMake(x, top, w, h));
    fillPath(front, body2);
    CGContextRestoreGState(C);
    linearFill(front, CGPointMake(x, top), CGPointMake(x + w, bottom), @[(__bridge id)body1, (__bridge id)body2]);

    /* top face */
    CGMutablePathRef topF = CGPathCreateMutable();
    CGPathMoveToPoint(topF, NULL, x, top);
    CGPathAddLineToPoint(topF, NULL, x + depth, top - depth * 0.6);
    CGPathAddLineToPoint(topF, NULL, x + w + depth, top - depth * 0.6);
    CGPathAddLineToPoint(topF, NULL, x + w, top);
    CGPathCloseSubpath(topF);
    fillPath(topF, body1);
    CGColorRef lidLine = rgba(0, 0, 0, 0.18);
    CGContextSetFillColorWithColor(C, lidLine);
    CGColorRelease(lidLine);
    CGContextFillRect(C, CGRectMake(x, top + lidH, w, 2));

    if (style == RED_DOTS) {
        CGContextSaveGState(C);
        CGContextAddPath(C, front);
        CGContextClip(C);
        CGColorRef dot = rgba(1, 1, 1, 0.9);
        CGContextSetFillColorWithColor(C, dot);
        CGColorRelease(dot);
        for (double yy = top + 8; yy < bottom; yy += 14)
            for (double xx = x + ((int)((yy - top) / 14) % 2 ? 4 : 11); xx < x + w; xx += 14)
                CGContextFillEllipseInRect(C, CGRectMake(xx - 2.2, yy - 2.2, 4.4, 4.4));
        CGContextRestoreGState(C);
    }

    double mx = x + w * 0.5;
    if (style == KRAFT) {
        twineLine(mx, top, mx, bottom);
        twineLine(x, top + h * 0.45, x + w, top + h * 0.45);
        twineLine(x + w, top + h * 0.45, x + w + depth, top + h * 0.45 - depth * 0.6);
        firSprig(mx + 6, top - depth * 0.3, fmin(1.2, w / 80));
        CGColorRef tw = rgba(0.78, 0.10, 0.12, 1);
        bow(mx, top - depth * 0.3, fmin(1.1, w / 90), tw);
        CGColorRelease(tw);
    } else {
        CGContextSetFillColorWithColor(C, ribbon);
        CGContextFillRect(C, CGRectMake(mx - w * 0.07, top, w * 0.14, h));
        CGContextFillRect(C, CGRectMake(x, top + h * 0.42, w, h * 0.12));
        CGMutablePathRef rs = CGPathCreateMutable();
        CGPathMoveToPoint(rs, NULL, x + w, top + h * 0.42);
        CGPathAddLineToPoint(rs, NULL, x + w + depth, top + h * 0.42 - depth * 0.6);
        CGPathAddLineToPoint(rs, NULL, x + w + depth, top + h * 0.54 - depth * 0.6);
        CGPathAddLineToPoint(rs, NULL, x + w, top + h * 0.54);
        CGPathCloseSubpath(rs);
        fillPath(rs, ribbon);
        CGPathRelease(rs);
        bow(mx + depth * 0.5, top - depth * 0.3, fmin(1.3, w / 70), ribbon);
        CGColorRelease(ribbon);
    }
    CGPathRelease(side); CGPathRelease(front); CGPathRelease(topF);
    CGColorRelease(body1); CGColorRelease(body2);
}

/* ---------- candy cane ---------- */

static void candyCane(double x, double y, double len, double angleDeg) {
    CGContextSaveGState(C);
    CGContextTranslateCTM(C, x, y);
    CGContextRotateCTM(C, angleDeg * M_PI / 180);
    double r = len * 0.17, wdt = len * 0.13;
    CGMutablePathRef center = CGPathCreateMutable();
    CGPathMoveToPoint(center, NULL, 0, len * 0.5);
    CGPathAddLineToPoint(center, NULL, 0, -len * 0.5 + r);
    CGPathAddArc(center, NULL, r, -len * 0.5 + r, r, M_PI, 0, false);
    CGPathAddLineToPoint(center, NULL, 2 * r, -len * 0.5 + r + r * 0.7);
    CGPathRef body = CGPathCreateCopyByStrokingPath(center, NULL, wdt, kCGLineCapRound, kCGLineJoinRound, 0);

    CGContextSaveGState(C);
    dropShadow(4, 3, 0.4);
    CGColorRef white = rgba(0.99, 0.97, 0.95, 1);
    fillPath(body, white);
    CGColorRelease(white);
    CGContextRestoreGState(C);

    CGContextSaveGState(C);
    CGContextAddPath(C, body);
    CGContextClip(C);
    CGColorRef red = rgba(0.84, 0.08, 0.12, 1);
    CGContextSetStrokeColorWithColor(C, red);
    CGColorRelease(red);
    CGContextSetLineWidth(C, wdt * 0.45);
    for (double t = -len; t < len; t += wdt * 1.1) {
        CGContextMoveToPoint(C, -len, t);
        CGContextAddLineToPoint(C, len, t - len * 0.9);
        CGContextStrokePath(C);
    }
    /* round shading */
    CGColorRef hi = rgba(1, 1, 1, 0.45);
    CGContextSetStrokeColorWithColor(C, hi);
    CGColorRelease(hi);
    CGContextSetLineWidth(C, wdt * 0.22);
    CGContextAddPath(C, center);
    CGContextTranslateCTM(C, -wdt * 0.18, 0);
    CGContextStrokePath(C);
    CGContextRestoreGState(C);

    CGPathRelease(body);
    CGPathRelease(center);
    CGContextRestoreGState(C);
}

/* ---------- Zimtstern (cinnamon star cookie) ---------- */

static void zimtstern(double x, double y, double r, double rot) {
    CGPathRef base = starPath(x, y, r, r * 0.55, 5, rot);
    CGContextSaveGState(C);
    dropShadow(3, 2, 0.4);
    CGColorRef brown = rgba(0.55, 0.33, 0.16, 1);
    fillPath(base, brown);
    CGColorRelease(brown);
    CGContextRestoreGState(C);
    CGPathRef icing = starPath(x - 0.5, y - 1.5, r * 0.84, r * 0.46, 5, rot);
    CGColorRef ice = rgba(0.99, 0.97, 0.93, 1);
    fillPath(icing, ice);
    CGColorRelease(ice);
    CGPathRelease(base);
    CGPathRelease(icing);
}

/* ---------- sled ---------- */

static void sled(double x, double y, double s) {
    /* x,y = left end of the runners on the ground; sled is ~150*s wide */
    CGContextSaveGState(C);
    CGContextTranslateCTM(C, x, y);
    CGContextScaleCTM(C, s, s);

    /* shadow */
    CGColorRef sh = rgba(0.25, 0.15, 0.05, 0.22);
    CGContextSetFillColorWithColor(C, sh);
    CGColorRelease(sh);
    CGContextFillEllipseInRect(C, CGRectMake(-4, -4, 150, 14));

    /* runners (dark red metal) with a curl at the front (right) */
    CGContextSetLineCap(C, kCGLineCapRound);
    CGContextSetLineJoin(C, kCGLineJoinRound);
    for (int k = 0; k < 2; k++) {
        double off = k == 0 ? 0 : -7;
        CGColorRef c = k == 0 ? rgba(0.62, 0.08, 0.10, 1) : rgba(0.42, 0.05, 0.07, 1);
        CGContextSetStrokeColorWithColor(C, c);
        CGColorRelease(c);
        CGContextSetLineWidth(C, 4.5);
        CGContextMoveToPoint(C, 4 + off, off);
        CGContextAddLineToPoint(C, 118 + off, off);
        CGContextAddCurveToPoint(C, 142 + off, off, 150 + off, -22 + off, 134 + off, -30 + off);
        CGContextAddCurveToPoint(C, 124 + off, -34 + off, 120 + off, -22 + off, 128 + off, -18 + off);
        CGContextStrokePath(C);
        /* struts */
        CGColorRef wood = rgba(0.52, 0.32, 0.15, 1);
        CGContextSetStrokeColorWithColor(C, wood);
        CGColorRelease(wood);
        CGContextSetLineWidth(C, 5);
        for (int sx = 20; sx <= 104; sx += 42) {
            CGContextMoveToPoint(C, sx + off, off);
            CGContextAddLineToPoint(C, sx + off + 4, -22 + off);
            CGContextStrokePath(C);
        }
    }
    /* seat slats */
    for (int i = 0; i < 3; i++) {
        CGMutablePathRef slat = CGPathCreateMutable();
        CGPathAddRoundedRect(slat, NULL, CGRectMake(10 + i * 2, -30 - i * 6.5, 112, 6), 2.5, 2.5);
        CGContextSaveGState(C);
        dropShadow(2, 1.5, 0.3);
        CGColorRef w1 = rgba(0.74, 0.50, 0.26, 1);
        fillPath(slat, w1);
        CGColorRelease(w1);
        CGContextRestoreGState(C);
        CGPathRelease(slat);
    }
    /* pull rope */
    CGColorRef rope = rgba(0.85, 0.75, 0.55, 1);
    CGContextSetStrokeColorWithColor(C, rope);
    CGColorRelease(rope);
    CGContextSetLineWidth(C, 2);
    CGContextMoveToPoint(C, 136, -26);
    CGContextAddCurveToPoint(C, 160, -10, 172, 4, 190, 0);
    CGContextStrokePath(C);
    CGContextRestoreGState(C);
}

/* ---------- hint text printed on the table (Fira Sans Bold) ---------- */
static void tableText(NSString *text, double centerX, double baselineY, double size) {
    CTFontRef font = CTFontCreateWithName(CFSTR("FiraSans-Bold"), size, NULL);
    NSString *ps = CFBridgingRelease(CTFontCopyPostScriptName(font));
    if (![ps isEqualToString:@"FiraSans-Bold"]) {
        fprintf(stderr, "warning: Fira Sans Bold not installed, using %s\n", ps.UTF8String);
    }
    CGColorRef ink = rgba(0.12, 0.20, 0.34, 0.92);
    NSDictionary *attrs = @{ (id)kCTFontAttributeName: (__bridge id)font,
                             (id)kCTForegroundColorAttributeName: (__bridge id)ink };
    CTLineRef line = CTLineCreateWithAttributedString(
        (__bridge CFAttributedStringRef)[[NSAttributedString alloc] initWithString:text attributes:attrs]);
    double w = CTLineGetTypographicBounds(line, NULL, NULL, NULL);
    CGContextSaveGState(C);
    /* the context is flipped (y down); flip back locally so the glyphs are upright */
    CGContextTranslateCTM(C, centerX - w / 2, baselineY);
    CGContextScaleCTM(C, 1, -1);
    CGContextSetTextPosition(C, 0, 0);
    CTLineDraw(line, C);
    CGContextRestoreGState(C);
    CFRelease(line);
    CGColorRelease(ink);
    CFRelease(font);
}

/* ---------- Santa flying away to the upper right after dropping presents ---------- */
static void fillEllipse(double cx, double cy, double w, double h, double r, double g, double b, double a) {
    CGColorRef c = rgba(r, g, b, a);
    CGContextSetFillColorWithColor(C, c);
    CGColorRelease(c);
    CGContextFillEllipseInRect(C, CGRectMake(cx - w / 2, cy - h / 2, w, h));
}
static void strokeLine(double x0, double y0, double x1, double y1, double w, double r, double g, double b, double a) {
    CGColorRef c = rgba(r, g, b, a);
    CGContextSetStrokeColorWithColor(C, c);
    CGColorRelease(c);
    CGContextSetLineWidth(C, w);
    CGContextSetLineCap(C, kCGLineCapRound);
    CGContextMoveToPoint(C, x0, y0);
    CGContextAddLineToPoint(C, x1, y1);
    CGContextStrokePath(C);
}

/* local coordinates: body center at origin, facing +x, y down */
static void reindeer(double x, double y, BOOL redNose, double phase) {
    CGContextSaveGState(C);
    CGContextTranslateCTM(C, x, y);
    const double R = 0.47, G = 0.30, B = 0.16;
    /* legs: front stretched forward, back stretched back (flying gallop) */
    strokeLine(7, 2, 15, 7 + phase, 2.2, R * 0.8, G * 0.8, B * 0.8, 1);
    strokeLine(4, 3, 11, 9 - phase, 2.2, R * 0.8, G * 0.8, B * 0.8, 1);
    strokeLine(-7, 2, -16, 6 - phase, 2.2, R * 0.8, G * 0.8, B * 0.8, 1);
    strokeLine(-4, 3, -12, 9 + phase, 2.2, R * 0.8, G * 0.8, B * 0.8, 1);
    fillEllipse(0, 0, 24, 10, R, G, B, 1);                 /* body */
    fillEllipse(-11, -3, 5, 4, 0.95, 0.92, 0.86, 1);         /* white tail */
    CGMutablePathRef neck = CGPathCreateMutable();          /* neck */
    CGPathMoveToPoint(neck, NULL, 6, -4);
    CGPathAddLineToPoint(neck, NULL, 12, -12);
    CGPathAddLineToPoint(neck, NULL, 16, -10);
    CGPathAddLineToPoint(neck, NULL, 11, 0);
    CGPathCloseSubpath(neck);
    CGColorRef nc = rgba(R, G, B, 1);
    fillPath(neck, nc);
    CGColorRelease(nc);
    CGPathRelease(neck);
    fillEllipse(16, -12, 9, 5.5, R, G, B, 1);               /* head */
    fillEllipse(17, -14, 1.6, 1.6, 0.1, 0.06, 0.04, 1);     /* eye */
    /* antlers */
    strokeLine(13, -14, 10, -21, 1.4, 0.36, 0.24, 0.14, 1);
    strokeLine(11, -18, 7, -20, 1.2, 0.36, 0.24, 0.14, 1);
    strokeLine(15, -14, 15, -22, 1.4, 0.36, 0.24, 0.14, 1);
    strokeLine(15, -19, 19, -21, 1.2, 0.36, 0.24, 0.14, 1);
    if (redNose) {
        fillEllipse(21, -11, 7, 7, 1, 0.2, 0.15, 0.35);     /* glow */
        fillEllipse(21, -11, 3.4, 3.4, 0.95, 0.12, 0.10, 1);
    } else {
        fillEllipse(20.5, -11, 2.2, 2.2, 0.2, 0.12, 0.08, 1);
    }
    CGContextRestoreGState(C);
}

static void sleighWithSanta(void) {
    /* sack of presents behind Santa */
    fillEllipse(-19, -12, 17, 16, 0.55, 0.38, 0.22, 1);
    strokeLine(-19, -20, -17, -25, 2, 0.40, 0.26, 0.14, 1);
    /* Santa: body, beard, face, hat */
    fillEllipse(-6, -11, 18, 18, 0.84, 0.10, 0.12, 1);
    fillEllipse(-6, -3, 18, 5, 0.97, 0.97, 0.97, 1);         /* fur trim */
    fillEllipse(-4, -22, 11, 10, 0.98, 0.83, 0.71, 1);       /* face */
    fillEllipse(-3, -17, 11, 10, 0.98, 0.98, 0.98, 1);       /* beard */
    fillEllipse(-1, -23, 1.5, 1.5, 0.15, 0.1, 0.08, 1);      /* eye */
    CGMutablePathRef hat = CGPathCreateMutable();
    CGPathMoveToPoint(hat, NULL, -10, -25);
    CGPathAddQuadCurveToPoint(hat, NULL, -6, -36, -15, -36);
    CGPathAddLineToPoint(hat, NULL, 2, -26);
    CGPathCloseSubpath(hat);
    CGColorRef hc = rgba(0.84, 0.10, 0.12, 1);
    fillPath(hat, hc);
    CGColorRelease(hc);
    CGPathRelease(hat);
    fillEllipse(-4, -26, 14, 4, 0.98, 0.98, 0.98, 1);        /* hat band */
    fillEllipse(-16, -36, 4.5, 4.5, 0.98, 0.98, 0.98, 1);    /* pompom */
    /* waving arm */
    strokeLine(1, -13, 9, -24, 4, 0.84, 0.10, 0.12, 1);
    fillEllipse(10, -25.5, 4.5, 4.5, 0.97, 0.97, 0.97, 1);

    /* sleigh body */
    CGMutablePathRef body = CGPathCreateMutable();
    CGPathMoveToPoint(body, NULL, -30, -16);
    CGPathAddQuadCurveToPoint(body, NULL, -36, -18, -34, -10);
    CGPathAddQuadCurveToPoint(body, NULL, -32, 6, -18, 7);
    CGPathAddLineToPoint(body, NULL, 16, 7);
    CGPathAddQuadCurveToPoint(body, NULL, 26, 6, 28, -6);
    CGPathAddQuadCurveToPoint(body, NULL, 31, -12, 26, -12);
    CGPathAddLineToPoint(body, NULL, 18, -4);
    CGPathAddLineToPoint(body, NULL, -26, -4);
    CGPathCloseSubpath(body);
    linearFill(body, CGPointMake(0, -16), CGPointMake(0, 8),
               cols(rgba(0.88, 0.16, 0.16, 1), rgba(0.55, 0.04, 0.07, 1)));
    CGContextAddPath(C, body);
    CGColorRef gold = rgba(0.95, 0.76, 0.30, 1);
    CGContextSetStrokeColorWithColor(C, gold);
    CGContextSetLineWidth(C, 1.6);
    CGContextStrokePath(C);
    CGPathRelease(body);
    /* runners */
    CGMutablePathRef run = CGPathCreateMutable();
    CGPathMoveToPoint(run, NULL, -30, 14);
    CGPathAddLineToPoint(run, NULL, 28, 14);
    CGPathAddQuadCurveToPoint(run, NULL, 38, 14, 36, 6);
    CGContextAddPath(C, run);
    CGContextSetLineWidth(C, 2.2);
    CGContextSetLineCap(C, kCGLineCapRound);
    CGContextStrokePath(C);
    CGPathRelease(run);
    CGColorRelease(gold);
    strokeLine(-18, 7, -18, 14, 1.8, 0.95, 0.76, 0.30, 1);
    strokeLine(12, 7, 12, 14, 1.8, 0.95, 0.76, 0.30, 1);
}

static void tinyPresent(double cx, double cy, double sz, double rot, double r, double g, double b) {
    CGContextSaveGState(C);
    CGContextTranslateCTM(C, cx, cy);
    CGContextRotateCTM(C, rot);
    CGColorRef c = rgba(r, g, b, 1);
    CGContextSetFillColorWithColor(C, c);
    CGColorRelease(c);
    CGContextFillRect(C, CGRectMake(-sz / 2, -sz / 2, sz, sz));
    CGColorRef rib = rgba(0.97, 0.84, 0.40, 1);
    CGContextSetFillColorWithColor(C, rib);
    CGColorRelease(rib);
    CGContextFillRect(C, CGRectMake(-sz * 0.09, -sz / 2, sz * 0.18, sz));
    CGContextFillRect(C, CGRectMake(-sz / 2, -sz * 0.09, sz, sz * 0.18));
    CGContextFillEllipseInRect(C, CGRectMake(-sz * 0.32, -sz * 0.78, sz * 0.3, sz * 0.3));
    CGContextFillEllipseInRect(C, CGRectMake(sz * 0.02, -sz * 0.78, sz * 0.3, sz * 0.3));
    CGContextRestoreGState(C);
}

/* Santa's sleigh at (x, y), climbing towards the upper right; a sparkle trail behind it and
 * three presents falling from the trail. Everything stays above the HAPPY row (y < ~92). */
static void flyingSanta(double x, double y) {
    /* sparkle trail: swoops down where the presents were dropped, then climbs to the sleigh */
    double x0 = 540, y0 = 40, xc = 720, yc = 90, x1 = x - 28, y1 = y + 4;
    for (int i = 0; i <= 60; i++) {
        double t = i / 60.0, u = 1 - t;
        double px = u * u * x0 + 2 * u * t * xc + t * t * x1;
        double py = u * u * y0 + 2 * u * t * yc + t * t * y1;
        double a = 0.15 + 0.75 * t;
        fillEllipse(px + rr(-2, 2), py + rr(-2, 2), 1.4 + 1.8 * t, 1.4 + 1.8 * t, 1, 0.93, 0.62, a);
        if (i % 9 == 4) {
            CGPathRef st = starPath(px, py - 5, 3.5 + 2 * t, 1.4 + 0.8 * t, 4, 0.3);
            CGColorRef sc = rgba(1, 0.95, 0.70, a);
            fillPath(st, sc);
            CGColorRelease(sc);
            CGPathRelease(st);
        }
    }
    /* dropped presents, tumbling down below the trail (with little motion streaks above them) */
    struct { double x, y, s, rot, r, g, b; } P[3] = {
        { 614, 76, 10, 0.35, 0.80, 0.12, 0.14 },
        { 702, 85, 11, -0.30, 0.16, 0.45, 0.28 },
        { 792, 84, 10, 0.55, 0.85, 0.12, 0.14 },
    };
    for (int i = 0; i < 3; i++) {
        strokeLine(P[i].x - 3, P[i].y - 9, P[i].x - 3, P[i].y - 14, 1, 1, 1, 1, 0.6);
        strokeLine(P[i].x + 3, P[i].y - 10, P[i].x + 3, P[i].y - 16, 1, 1, 1, 1, 0.6);
        tinyPresent(P[i].x, P[i].y, P[i].s, P[i].rot, P[i].r, P[i].g, P[i].b);
    }

    CGContextSaveGState(C);
    CGContextTranslateCTM(C, x, y);
    CGContextRotateCTM(C, -0.20);          /* nose up: flying away to the upper right */
    CGContextScaleCTM(C, 0.75, 0.75);
    CGColorRef glow = rgba(1, 0.95, 0.75, 0.55);
    CGContextSetShadowWithColor(C, CGSizeZero, 6, glow);
    CGColorRelease(glow);
    /* reins from sleigh to the reindeer */
    strokeLine(30, -6, 150, -12, 1, 0.95, 0.76, 0.30, 0.9);
    reindeer(60, -6, NO, 1.5);
    reindeer(95, -9, NO, -1.5);
    reindeer(130, -12, YES, 1.0);
    sleighWithSanta();
    CGContextRestoreGState(C);
}

/* ---------- easter egg: a painted Easter egg in a straw nest, hidden far outside the window ---------- */
#define EGG_X 1700.0
#define EGG_Y 1000.0

static CGPathRef eggPath(double cx, double cy, double w, double h) {
    /* egg outline: narrower, rounder top; fuller bottom (cy = center, y down) */
    double top = cy - h * 0.55, bot = cy + h * 0.45, hw = w / 2;
    CGMutablePathRef p = CGPathCreateMutable();
    CGPathMoveToPoint(p, NULL, cx, top);
    CGPathAddCurveToPoint(p, NULL, cx + hw * 0.78, top, cx + hw, cy - h * 0.05, cx + hw, cy + h * 0.10);
    CGPathAddCurveToPoint(p, NULL, cx + hw, bot - h * 0.12, cx + hw * 0.55, bot, cx, bot);
    CGPathAddCurveToPoint(p, NULL, cx - hw * 0.55, bot, cx - hw, bot - h * 0.12, cx - hw, cy + h * 0.10);
    CGPathAddCurveToPoint(p, NULL, cx - hw, cy - h * 0.05, cx - hw * 0.78, top, cx, top);
    CGPathCloseSubpath(p);
    return p;
}

static void straw(double x0, double y, double x1, double bend, double width, double r, double g, double b) {
    CGColorRef c = rgba(r, g, b, 0.95);
    CGContextSetStrokeColorWithColor(C, c);
    CGColorRelease(c);
    CGContextSetLineWidth(C, width);
    CGContextSetLineCap(C, kCGLineCapRound);
    CGContextMoveToPoint(C, x0, y);
    CGContextAddQuadCurveToPoint(C, (x0 + x1) / 2, y + bend, x1, y + rr(-6, 6));
    CGContextStrokePath(C);
}

static void easterEgg(double cx, double cy) {
    const double w = 62, h = 82;
    /* straw nest behind the egg */
    for (int i = 0; i < 70; i++) {
        double a0 = rr(0, M_PI), len = rr(40, 70), y = cy + h * 0.30 + rr(-8, 12);
        double x0 = cx + cos(a0) * rr(10, 52), x1 = x0 + (frand() < 0.5 ? -1 : 1) * len;
        BOOL light = frand() < 0.5;
        straw(x0, y, x1, rr(-10, 8), rr(1.2, 2.2), light ? 0.86 : 0.70, light ? 0.72 : 0.55, light ? 0.42 : 0.28);
    }
    /* the egg, with a soft shadow on the snow */
    CGPathRef egg = eggPath(cx, cy, w, h);
    CGContextSaveGState(C);
    dropShadow(8, 4, 0.30);
    CGColorRef base = rgba(0.55, 0.78, 0.93, 1);
    fillPath(egg, base);
    CGColorRelease(base);
    CGContextRestoreGState(C);

    CGContextSaveGState(C);
    CGContextAddPath(C, egg);
    CGContextClip(C);
    linearFill(egg, CGPointMake(cx - w / 2, cy - h / 2), CGPointMake(cx + w / 2, cy + h / 2),
               cols(rgba(0.68, 0.87, 0.98, 1), rgba(0.42, 0.66, 0.88, 1)));
    /* pink band with a white zigzag */
    CGColorRef pink = rgba(0.96, 0.55, 0.68, 1);
    CGContextSetFillColorWithColor(C, pink);
    CGColorRelease(pink);
    CGContextFillRect(C, CGRectMake(cx - w, cy - 6, 2 * w, 16));
    CGColorRef white = rgba(1, 1, 1, 0.95);
    CGContextSetStrokeColorWithColor(C, white);
    CGColorRelease(white);
    CGContextSetLineWidth(C, 2.4);
    CGContextSetLineJoin(C, kCGLineJoinRound);
    CGContextMoveToPoint(C, cx - w, cy + 2);
    int k = 0;
    for (double x = cx - w; x <= cx + w; x += 7, k++) CGContextAddLineToPoint(C, x, cy + 2 + ((k % 2) ? -4 : 4));
    CGContextStrokePath(C);
    /* yellow stripes and white dots */
    CGColorRef yel = rgba(0.99, 0.86, 0.35, 1);
    CGContextSetFillColorWithColor(C, yel);
    CGContextFillRect(C, CGRectMake(cx - w, cy - 22, 2 * w, 5));
    CGContextFillRect(C, CGRectMake(cx - w, cy + 22, 2 * w, 5));
    CGColorRelease(yel);
    double dots[6][2] = { {-14, -34}, {0, -38}, {14, -34}, {-18, 34}, {0, 36}, {18, 34} };
    for (int i = 0; i < 6; i++) fillEllipse(cx + dots[i][0], cy + dots[i][1], 6, 6, 1, 1, 1, 0.95);
    /* glossy highlight */
    fillEllipse(cx - w * 0.20, cy - h * 0.26, w * 0.22, h * 0.26, 1, 1, 1, 0.35);
    CGContextRestoreGState(C);
    CGPathRelease(egg);

    /* a few straws in front of the egg's foot */
    for (int i = 0; i < 18; i++) {
        double x0 = cx + rr(-40, 30), y = cy + h * 0.40 + rr(-3, 6);
        straw(x0, y, x0 + rr(20, 40), rr(-5, 4), 1.4, 0.80, 0.64, 0.34);
    }
}

/* ---------- scatter over the rest of the 3400x2200 image ----------
 * Users resize the DMG window, so everything outside the designed WIN_W x WIN_H area gets an
 * even, uncramped sprinkle of small decorations (rejection sampling with a minimum spacing). */
static void scatterOutsideWindow(double W, double H) {
    const double minDist = 210, margin = 30;
    double px[600], py[600];
    int n = 0, tries = 0;
    while (n < 600 && tries < 60000) {
        tries++;
        double x = rr(-20, W + 20), y = rr(-20, H + 20);
        if (x < WIN_W + margin && y < WIN_H + margin) continue;    /* designed window area */
        if (y < groundY(x) + 50) continue;                         /* only in the snow, not the sky */
        if (hypot(x - EGG_X, y - EGG_Y) < 170) continue;           /* keep the easter egg on its own */
        BOOL ok = YES;
        for (int i = 0; i < n && ok; i++) {
            double dx = px[i] - x, dy = py[i] - y;
            if (dx * dx + dy * dy < minDist * minDist) ok = NO;
        }
        if (!ok) continue;
        px[n] = x; py[n] = y; n++;
    }
    BoxStyle styles[4] = { KRAFT, RED_DOTS, GREEN, GOLD };
    for (int i = 0; i < n; i++) {
        double k = frand(), x = px[i], y = py[i];
        if (k < 0.36) {
            double w = rr(38, 66), h = w * rr(0.6, 0.95);
            present(x - w / 2, y + h / 2, w, h, styles[(int)rr(0, 3.999)]);
        } else if (k < 0.60) {
            candyCane(x, y, rr(52, 74), rr(-50, 50));
        } else if (k < 0.82) {
            zimtstern(x, y, rr(11, 16), rr(0, 1.2));
        } else if (k < 0.94) {
            BOOL gold = frand() < 0.5;
            bauble(x, y, rr(10, 14), gold ? 0.88 : 0.80, gold ? 0.66 : 0.06, gold ? 0.22 : 0.09);
        } else {
            sled(x - 60, y + 20, rr(0.7, 0.85));
        }
    }
    printf("Scattered %d decorations outside the %dx%d window area\n", n, WIN_W, WIN_H);
    easterEgg(EGG_X, EGG_Y);
}

/* Handwritten signature (Resources/signature.png: black ink as alpha, cropped) drawn as
 * ink into the box x..x+w at top y, keeping its aspect ratio. Drawn after the snowfall so
 * no flakes sit on the ink. */
static void drawSignature(NSString *path, double x, double y, double w) {
    NSImage *img = [[NSImage alloc] initWithContentsOfFile:path];
    CGImageRef mask = [img CGImageForProposedRect:NULL context:nil hints:nil];
    if (!mask) { fprintf(stderr, "warning: no signature at %s\n", path.UTF8String); return; }
    double h = w * CGImageGetHeight(mask) / CGImageGetWidth(mask);
    CGContextSaveGState(C);
    /* straighten: the handwriting rises to the right, rotate it clockwise around the box center */
    CGContextTranslateCTM(C, x + w / 2, y + h / 2);
    CGContextRotateCTM(C, SIG_ROT * M_PI / 180.0);
    CGContextTranslateCTM(C, -(x + w / 2), -(y + h / 2));
    /* flipped context: flip locally so the image is upright */
    CGContextTranslateCTM(C, x, y + h);
    CGContextScaleCTM(C, 1, -1);
    CGRect r = CGRectMake(0, 0, w, h);
    CGContextClipToMask(C, r, mask);
    CGColorRef ink = rgba(0.12, 0.12, 0.13, 0.95);   /* near-black dark gray, like a felt pen */
    CGContextSetFillColorWithColor(C, ink);
    CGContextFillRect(C, r);
    CGColorRelease(ink);
    CGContextRestoreGState(C);
}

int main(int argc, const char *argv[]) {
    @autoreleasepool {
        if (argc < 2) { fprintf(stderr, "Usage: %s <out.png> [signature.png]\n", argv[0]); return 1; }
        size_t W = (size_t)DRAW_W, H = (size_t)DRAW_H;

        CGColorSpaceRef cs = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
        C = CGBitmapContextCreate(NULL, W, H, 8, 0, cs, (CGBitmapInfo)kCGImageAlphaPremultipliedLast);
        CGColorSpaceRelease(cs);
        /* top-left origin, y down, 1 unit = 1 window point */
        CGContextTranslateCTM(C, 0, H);
        CGContextScaleCTM(C, 1, -1);
        CGContextSetShouldAntialias(C, true);

        srand48(1225);
        drawLandscape();

        srand48(2026);
        scatterOutsideWindow((double)W, (double)H);

        /* scattered pieces first (furthest back) */
        /* the signature sits right of the sled (x 676-1036, y ~210-420, drawn last);
         * the stars sit in the gaps of its upper edge */
        candyCane(352, 300, 70, -28);
        sled(420, 328, 0.85);
        present(452, 296, 40, 30, KRAFT);
        zimtstern(760, 214, 14, 0.2);
        zimtstern(640, 380, 12, 0.9);
        zimtstern(905, 222, 13, 0.5);
        candyCane(1064, 300, 60, 24);
        zimtstern(1122, 600, 13, 1.1);

        flyingSanta(940, 50);

        /* bottom-right corner: a small present and a candy cane */
        present(1040, 712, 46, 38, RED_DOTS);   /* right of and below the "-" key (x <= 1029) */
        candyCane(1112, 652, 60, -12);

        /* tree: drawn in its original 664-high coordinates, scaled 1.12x around its trunk base
         * (82, 615) and moved down 80 pt so it stands on the taller window's ground */
        CGContextSaveGState(C);
        CGContextTranslateCTM(C, 70, 695);   /* 12 pt left: keeps the widest tier clear of the Shift key */
        CGContextScaleCTM(C, 1.12, 1.12);
        CGContextTranslateCTM(C, -82, -615);
        drawTree();
        CGContextRestoreGState(C);

        /* presents under the tree (front) */
        /* (kept left of x ~ 245: the Shift/app key sits at x 280 with its "Xmas 2026" label below) */
        present(-40, 706, 74, 64, GOLD);
        present(26, 710, 92, 78, RED_DOTS);
        present(124, 712, 92, 62, KRAFT);
        present(204, 712, 40, 34, GREEN);

        /* hint below the keyboard (right of the "Xmas 2026" app label, above any path bar) */
        srand48(2412);
        drawSnowfall(CGRectMake(430, 680, 500, 24));
        tableText(@"Ziehe Buchstaben auf den Desktop um selber Texte zu schreiben", 676, 698, 15);
        if (argc > 2) drawSignature(@(argv[2]), SIG_X, SIG_Y, SIG_W);

        CGImageRef out = CGBitmapContextCreateImage(C);
        NSBitmapImageRep *rep = [[NSBitmapImageRep alloc] initWithCGImage:out];
        CGImageRelease(out);
        CGContextRelease(C);
        [[rep representationUsingType:NSBitmapImageFileTypePNG properties:@{}] writeToFile:@(argv[1]) atomically:YES];
        printf("Wrote %s (%zux%zu)\n", argv[1], W, H);
    }
    return 0;
}
