/*
 * Draws the Xmas 2026 DMG background on top of the light wood base:
 *   - a large Christmas tree on the left, about 1/3 cut off by the window edge
 *     (garland lights, red/gold baubles, German straw stars, gold star on top)
 *   - German-style presents under the tree (kraft paper + red/white baker's twine + fir sprig,
 *     red with white dots, green with red ribbon)
 *   - a small wooden sled carrying a present, candy canes and Zimtsterne scattered on the wood
 *
 * Everything is placed in window points (1 px = 1 pt, top-left origin) inside the visible DMG
 * window (WIN_W x WIN_H, must match build_2027_dmg.m) and kept clear of the tile positions.
 * The rest of the 3400x2200 image stays plain wood (Finder does not tile backgrounds).
 * Keep everything above y ~ 632: a Finder path bar (user setting) covers the bottom ~28 pt.
 *
 * Usage: generate_xmas_bg <light-wood-bg.png> <out.png>
 */
#import <Cocoa/Cocoa.h>
#import <CoreText/CoreText.h>
#include <math.h>

#define WIN_W 1160
#define WIN_H 664

static CGContextRef C;

static CGColorRef rgba(double r, double g, double b, double a) {
    return CGColorCreateSRGB(r, g, b, a);
}
static double frand(void) { return drand48(); }
static double rr(double lo, double hi) { return lo + (hi - lo) * frand(); }

/* Shadow offsets are in device space (y up), so a drop "down" on screen is a negative y. */
static void dropShadow(double blur, double dy, double alpha) {
    CGColorRef c = rgba(0.18, 0.10, 0.03, alpha);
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

    /* shadow on the wood + trunk */
    CGColorRef sh = rgba(0.25, 0.15, 0.05, 0.22);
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
    CGColorRef ink = rgba(0.24, 0.14, 0.06, 0.92);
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
}

int main(int argc, const char *argv[]) {
    @autoreleasepool {
        if (argc < 3) { fprintf(stderr, "Usage: %s <light-wood-bg.png> <out.png>\n", argv[0]); return 1; }
        NSBitmapImageRep *wood = [NSBitmapImageRep imageRepWithData:[NSData dataWithContentsOfFile:@(argv[1])]];
        if (!wood) { fprintf(stderr, "cannot read %s\n", argv[1]); return 1; }
        size_t W = (size_t)wood.pixelsWide, H = (size_t)wood.pixelsHigh;

        CGColorSpaceRef cs = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
        C = CGBitmapContextCreate(NULL, W, H, 8, 0, cs, (CGBitmapInfo)kCGImageAlphaPremultipliedLast);
        CGColorSpaceRelease(cs);
        CGContextDrawImage(C, CGRectMake(0, 0, W, H), wood.CGImage);
        /* top-left origin, y down, 1 unit = 1 window point */
        CGContextTranslateCTM(C, 0, H);
        CGContextScaleCTM(C, 1, -1);
        CGContextSetShouldAntialias(C, true);

        srand48(2026);
        scatterOutsideWindow((double)W, (double)H);

        /* scattered pieces first (furthest back) */
        candyCane(452, 262, 74, -28);
        zimtstern(560, 300, 15, 0.2);
        zimtstern(588, 222, 12, 0.9);
        sled(760, 300, 0.85);
        present(792, 268, 40, 30, KRAFT);
        candyCane(1070, 250, 66, 24);
        zimtstern(1010, 300, 13, 0.5);
        zimtstern(1122, 520, 13, 1.1);

        /* bottom-right corner: a small present and a candy cane */
        present(1010, 612, 52, 44, RED_DOTS);
        candyCane(1112, 572, 60, -12);

        drawTree();

        /* presents under the tree (front) */
        present(-30, 626, 74, 64, GOLD);
        present(40, 630, 92, 78, RED_DOTS);
        present(150, 632, 104, 66, KRAFT);
        present(262, 630, 58, 46, GREEN);

        /* hint below the keyboard (right of the "Xmas 2026" app label, above any path bar) */
        tableText(@"Ziehe Buchstaben in ein leeres Finder-Fenster um selber Texte zu schreiben", 726, 618, 15);

        CGImageRef out = CGBitmapContextCreateImage(C);
        NSBitmapImageRep *rep = [[NSBitmapImageRep alloc] initWithCGImage:out];
        CGImageRelease(out);
        CGContextRelease(C);
        [[rep representationUsingType:NSBitmapImageFileTypePNG properties:@{}] writeToFile:@(argv[2]) atomically:YES];
        printf("Wrote %s (%zux%zu)\n", argv[2], W, H);
    }
    return 0;
}
