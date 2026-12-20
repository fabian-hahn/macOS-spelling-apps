#!/bin/sh
set -eu

RES_SRC="$1"
WORK_DIR="$2"
APP_RES="$3"

ICTOOL="/Applications/Xcode.app/Contents/Applications/Icon Composer.app/Contents/Executables/ictool"
mkdir -p "$WORK_DIR/actool" "$WORK_DIR/iconsets" "$APP_RES"

# 1. No Assets.car: the app icon and all tiles ship only as .icns (max 512 px), which
#    every macOS version (pre- and post-Liquid Glass) reads via CFBundleIconFile /
#    CFBundleTypeIconFile. Remove any stale catalog from earlier builds.
rm -f "$APP_RES/Assets.car"
OXIPNG="$(command -v oxipng || true)"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

# 2. Compile tiny helper to frame document tile PNGs to macOS's exact 412x412@(50,50)
#    app-icon grid inside 512x512 so letter tiles match Xmas 2026.app pixel-for-pixel!
PAD_HELPER="$WORK_DIR/pad_tile"
cat > "$WORK_DIR/pad_tile.m" <<'EOF'
#import <Cocoa/Cocoa.h>
int main(int argc, const char *argv[]) {
    @autoreleasepool {
        if (argc < 3) return 1;
        NSImage *src = [[NSImage alloc] initWithContentsOfFile:[NSString stringWithUTF8String:argv[1]]];
        if (!src) return 1;
        NSBitmapImageRep *rep = [[NSBitmapImageRep alloc]
            initWithBitmapDataPlanes:NULL pixelsWide:512 pixelsHigh:512
            bitsPerSample:8 samplesPerPixel:4 hasAlpha:YES isPlanar:NO
            colorSpaceName:NSCalibratedRGBColorSpace bytesPerRow:0 bitsPerPixel:0];
        [NSGraphicsContext saveGraphicsState];
        NSGraphicsContext *ctx = [NSGraphicsContext graphicsContextWithBitmapImageRep:rep];
        [NSGraphicsContext setCurrentContext:ctx];
        [ctx setImageInterpolation:NSImageInterpolationHigh];
        NSShadow *sh = [[NSShadow alloc] init];
        [sh setShadowColor:[NSColor colorWithCalibratedRed:0.40 green:0.0 blue:0.03 alpha:0.22]]; /* red candy shadow */
        [sh setShadowOffset:NSMakeSize(0.0, -4.0)];
        [sh setShadowBlurRadius:7.0];
        [sh set];
        [src drawInRect:NSMakeRect(50.0, 50.0, 412.0, 412.0)
               fromRect:NSZeroRect operation:NSCompositingOperationSourceOver fraction:1.0];
        [NSGraphicsContext restoreGraphicsState];
        [[rep representationUsingType:NSBitmapImageFileTypePNG properties:@{}]
            writeToFile:[NSString stringWithUTF8String:argv[2]] atomically:YES];
    }
    return 0;
}
EOF
clang -fobjc-arc -O2 "$WORK_DIR/pad_tile.m" -o "$PAD_HELPER" -framework Cocoa

# Candy look: ictool renders opaque icons, candy_tile makes the keycap body see-through.
# Switched OFF (owner decision 2026-12-20): macOS 26 puts a translucent app icon into the grey "legacy"
# frame, so all icons are opaque now for a uniform look. OPAQUE_ICONS=0 brings the candy glass back.
OPAQUE_ICONS="${OPAQUE_ICONS:-1}"
# (glyph found as the difference to a render without the "Glyph" group).
CANDY_HELPER="$WORK_DIR/candy_tile"
clang -fobjc-arc -O2 "$SCRIPT_DIR/candy_tile.m" -o "$CANDY_HELPER" -framework Cocoa

# 3. Helper to build multi-size .icns from a 512x512 PNG
make_icns_from_512() {
    SRC_PNG="$1"
    OUT_ICNS="$2"
    BASE="$(basename "$OUT_ICNS" .icns)"
    SET="$WORK_DIR/iconsets/${BASE}.iconset"
    rm -rf "$SET"
    mkdir -p "$SET"

    # Max 256 px (owner decision): icon_256x256 / icon_128x128@2x are the largest entries.
    # The DMG shows tiles at 78 pt (156 px on Retina), so 256 px is plenty and keeps the DMG small.
    sips -z 256 256 "$SRC_PNG" --out "$SET/icon_256x256.png" >/dev/null
    cp "$SET/icon_256x256.png" "$SET/icon_128x128@2x.png"
    sips -z 128 128 "$SRC_PNG" --out "$SET/icon_128x128.png" >/dev/null
    sips -z 64  64  "$SRC_PNG" --out "$SET/icon_32x32@2x.png" >/dev/null
    sips -z 32  32  "$SRC_PNG" --out "$SET/icon_32x32.png" >/dev/null
    cp "$SET/icon_32x32.png" "$SET/icon_16x16@2x.png"
    sips -z 16  16  "$SRC_PNG" --out "$SET/icon_16x16.png" >/dev/null

    # Lossless PNG recompression (~-33%) when oxipng is installed (brew install oxipng)
    if [ -n "$OXIPNG" ]; then
        "$OXIPNG" --opt max --strip safe -q "$SET"/*.png
    fi

    iconutil -c icns "$SET" -o "$OUT_ICNS"
    # iconutil re-encodes PNGs; put the optimized bytes back
    if [ -n "$OXIPNG" ]; then
        python3 "$SCRIPT_DIR/repack_icns.py" "$OUT_ICNS" "$SET"
    fi
}

# 4. Render AppIcon.icon and all 44 Tile*.icon, all framed to the classic macOS
#    412x412@(50,50) app-icon grid so the Shift app icon and tiles match exactly.
render_one_icon() {
    ICON_BUNDLE="$1"
    PAD_TO_APP_GRID="$2"
    OUT_DIR="${3:-$APP_RES}"
    OPAQUE="${4:-$OPAQUE_ICONS}"   # 1 = keep ictool's opaque render (no candy translucency)
    BASE="$(basename "$ICON_BUNDLE" .icon)"
    TMP_PNG="$WORK_DIR/iconsets/${BASE}_512.png"
    FINAL_PNG="$WORK_DIR/iconsets/${BASE}_final.png"

    BODY_BUNDLE="$WORK_DIR/iconsets/${BASE}_body.icon"
    BODY_PNG="$WORK_DIR/iconsets/${BASE}_body.png"
    FULL_PNG="$WORK_DIR/iconsets/${BASE}_full.png"

    "$ICTOOL" "$ICON_BUNDLE" \
        --export-image --output-file "$FULL_PNG" \
        --platform macOS --rendition Default --width 256 --height 256 --scale 2 >/dev/null
    if [ "$OPAQUE" = "1" ]; then
        mv "$FULL_PNG" "$TMP_PNG"
    else
    rm -rf "$BODY_BUNDLE"
    cp -R "$ICON_BUNDLE" "$BODY_BUNDLE"
    python3 -c 'import json,sys; p=sys.argv[1]+"/icon.json"; j=json.load(open(p)); j["groups"]=[g for g in j["groups"] if g.get("name")!="Glyph"]; json.dump(j,open(p,"w"))' "$BODY_BUNDLE"
    "$ICTOOL" "$BODY_BUNDLE" \
        --export-image --output-file "$BODY_PNG" \
        --platform macOS --rendition Default --width 256 --height 256 --scale 2 >/dev/null
    "$CANDY_HELPER" "$FULL_PNG" "$BODY_PNG" "$TMP_PNG"
    rm -rf "$BODY_BUNDLE" "$BODY_PNG" "$FULL_PNG"
    fi

    if [ "$PAD_TO_APP_GRID" = "1" ]; then
        "$PAD_HELPER" "$TMP_PNG" "$FINAL_PNG"
        make_icns_from_512 "$FINAL_PNG" "$OUT_DIR/${BASE}.icns"
        rm -f "$TMP_PNG" "$FINAL_PNG"
    else
        make_icns_from_512 "$TMP_PNG" "$OUT_DIR/${BASE}.icns"
        rm -f "$TMP_PNG"
    fi
}

# App icon (Shift key) is ALWAYS opaque: macOS 26 puts a translucent app icon into the grey "legacy" frame
render_one_icon "$RES_SRC/AppIcon.icon" 1 "$APP_RES" 1
# "2027" disk-image volume icon: rendered next to the work files, NOT into the app bundle
if [ -d "$RES_SRC/VolumeIcon.icon" ]; then
    render_one_icon "$RES_SRC/VolumeIcon.icon" 1 "$WORK_DIR"
fi

PIDS=""
COUNT=0
for b in "$RES_SRC"/Tile*.icon; do
    render_one_icon "$b" 1 &
    PIDS="$PIDS $!"
    COUNT=$((COUNT + 1))
    if [ $((COUNT % 6)) -eq 0 ]; then
        for p in $PIDS; do wait "$p"; done
        PIDS=""
    fi
done
for p in $PIDS; do wait "$p"; done

echo "Compiled Shift-key AppIcon.icns + $COUNT red keycap Tile*.icns into $APP_RES"
