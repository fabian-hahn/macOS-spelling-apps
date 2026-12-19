#import <Cocoa/Cocoa.h>

/*
 * candy_tile <full.png> <body.png> <out.png> [body-alpha]
 *
 * Makes a keycap see-through like a red hard candy. ictool always renders .icon bundles
 * fully opaque (fill alpha and the Clear renditions are ignored/flattened), so build_tiles.sh
 * renders each icon twice: complete (<full>) and without its "Glyph" group (<body>).
 * Where both renders match it is keycap body -> alpha <body-alpha> (default 0.80), rising to
 * ~0.97 at the rim (candy is denser at the edge) and kept high where the sheen is bright.
 * Where they differ it is the glyph (and its shadow) -> stays opaque.
 */

static inline double sstep(double a, double b, double x) {
    double t = (x - a) / (b - a);
    t = t < 0 ? 0 : t > 1 ? 1 : t;
    return t * t * (3 - 2 * t);
}

/* Draws a PNG into a straight-alpha-ready RGBA8 premultiplied buffer of size w x h. */
static uint8_t *loadRGBA(NSString *path, size_t *w, size_t *h) {
    NSImage *img = [[NSImage alloc] initWithContentsOfFile:path];
    CGImageRef cg = [img CGImageForProposedRect:NULL context:nil hints:nil];
    if (!cg) return NULL;
    *w = CGImageGetWidth(cg);
    *h = CGImageGetHeight(cg);
    uint8_t *buf = calloc(*w * *h * 4, 1);
    CGColorSpaceRef cs = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    CGContextRef ctx = CGBitmapContextCreate(buf, *w, *h, 8, *w * 4, cs, (CGBitmapInfo)kCGImageAlphaPremultipliedLast);
    CGContextDrawImage(ctx, CGRectMake(0, 0, *w, *h), cg);
    CGContextRelease(ctx);
    CGColorSpaceRelease(cs);
    return buf;
}

int main(int argc, const char *argv[]) {
    @autoreleasepool {
        if (argc < 4) {
            fprintf(stderr, "usage: %s full.png body.png out.png [body-alpha]\n", argv[0]);
            return 1;
        }
        double A = argc > 4 ? atof(argv[4]) : 0.85;   /* body alpha in the middle */
        double E = argc > 5 ? atof(argv[5]) : 0.88;    /* where the denser rim starts (0..1) */
        size_t w, h, w2, h2;
        uint8_t *f = loadRGBA(@(argv[1]), &w, &h);
        uint8_t *b = loadRGBA(@(argv[2]), &w2, &h2);
        if (!f || !b || w != w2 || h != h2) { fprintf(stderr, "candy_tile: bad input\n"); return 1; }

        uint8_t *o = calloc(w * h * 4, 1);
        for (size_t y = 0; y < h; y++) {
            for (size_t x = 0; x < w; x++) {
                size_t i = (y * w + x) * 4;
                double fa = f[i + 3] / 255.0;
                if (fa <= 0.002) continue;
                double fr = f[i] / 255.0 / fa, fg = f[i + 1] / 255.0 / fa, fb = f[i + 2] / 255.0 / fa;
                double ba = b[i + 3] / 255.0;
                double br = 0, bg = 0, bb = 0;
                if (ba > 0.002) { br = b[i] / 255.0 / ba; bg = b[i + 1] / 255.0 / ba; bb = b[i + 2] / 255.0 / ba; }

                double lumF = 0.3 * fr + 0.6 * fg + 0.1 * fb;
                double lumB = 0.3 * br + 0.6 * bg + 0.1 * bb;
                double white  = sstep(0.04, 0.30, lumF - lumB);    /* the white glyph */
                double shadow = sstep(0.00, 0.20, lumB - lumF);    /* the glyph's soft shadow */

                double rx = fabs((x + 0.5) / w * 2 - 1), ry = fabs((y + 0.5) / h * 2 - 1);
                double r = pow(pow(rx, 5) + pow(ry, 5), 0.2);      /* squircle-ish, 1 = edge */
                double yn = (y + 0.5) / h;                          /* 0 = top, 1 = bottom */
                double rim = sstep(E, 0.99, r);                     /* glass is denser at the edge */

                /* see-through body: the glyph-less render, deeper red towards the rim */
                double cr = br * (1 - 0.25 * rim), cg = bg * (1 - 0.35 * rim), cb = bb * (1 - 0.35 * rim);
                double a = A + (0.93 - A) * rim;
                /* caustic: light gathering in the lower half, like the candy photo */
                double glow = sstep(0.45, 0.95, yn) * (1 - rim);
                cr += 0.22 * glow; cg += 0.05 * glow; cb += 0.05 * glow;
                /* specular sheen from the render stays bright and opaque */
                double spec = sstep(0.40, 0.80, lumB);
                a = fmax(a, spec);
                /* thin bright inner edge on the upper half (fresnel highlight) */
                double edge = exp(-pow((r - 0.962) / 0.010, 2)) * sstep(0.75, 0.15, yn) * 0.45;
                cr += (1 - cr) * edge; cg += (1 - cg) * edge; cb += (1 - cb) * edge;
                a = fmax(a, edge);
                /* glyph shadow: slightly darker and a bit denser, glyph: opaque white */
                cr *= 1 - 0.35 * shadow; cg *= 1 - 0.35 * shadow; cb *= 1 - 0.35 * shadow;
                a += (1 - a) * 0.25 * shadow;
                fr = cr + (fr - cr) * white; fg = cg + (fg - cg) * white; fb = cb + (fb - cb) * white;
                double outA = fa * (a + (1 - a) * white);
                /* write premultiplied for the CGImage below */
                o[i]     = (uint8_t)lround(fmin(fr, 1) * outA * 255);
                o[i + 1] = (uint8_t)lround(fmin(fg, 1) * outA * 255);
                o[i + 2] = (uint8_t)lround(fmin(fb, 1) * outA * 255);
                o[i + 3] = (uint8_t)lround(outA * 255);
            }
        }

        CGColorSpaceRef cs = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
        CGContextRef ctx = CGBitmapContextCreate(o, w, h, 8, w * 4, cs, (CGBitmapInfo)kCGImageAlphaPremultipliedLast);
        CGImageRef out = CGBitmapContextCreateImage(ctx);
        NSBitmapImageRep *rep = [[NSBitmapImageRep alloc] initWithCGImage:out];
        BOOL ok = [[rep representationUsingType:NSBitmapImageFileTypePNG properties:@{}]
                      writeToFile:@(argv[3]) atomically:YES];
        CGImageRelease(out);
        CGContextRelease(ctx);
        CGColorSpaceRelease(cs);
        free(f); free(b); free(o);
        return ok ? 0 : 1;
    }
}
