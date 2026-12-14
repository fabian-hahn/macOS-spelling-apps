#!/bin/sh
set -eu

RES_SRC="$1"
WORK_DIR="$2"
APP_RES="$3"

ICTOOL="/Applications/Xcode.app/Contents/Applications/Icon Composer.app/Contents/Executables/ictool"
mkdir -p "$WORK_DIR/actool" "$WORK_DIR/iconsets" "$APP_RES"

# 1. Compile AppIcon.icon + all 37 Tile*.icon bundles into Assets.car
xcrun actool \
    "$RES_SRC/AppIcon.icon" \
    "$RES_SRC"/Tile*.icon \
    --compile "$WORK_DIR/actool" \
    --output-partial-info-plist "$WORK_DIR/actool/partial-info.plist" \
    --app-icon AppIcon \
    --platform macosx \
    --minimum-deployment-target 11.0 >/dev/null

if [ -f "$WORK_DIR/actool/Assets.car" ]; then
    cp "$WORK_DIR/actool/Assets.car" "$APP_RES/Assets.car"
fi

# 2. Compile tiny helper to frame document tile PNGs to macOS's exact 412x412@(50,50)
#    app-icon grid inside 512x512 so letter tiles match Document Letters.app pixel-for-pixel!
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
        [sh setShadowColor:[NSColor colorWithCalibratedWhite:0.0 alpha:0.28]];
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

# 3. Helper to build multi-size .icns from a 512x512 PNG
make_icns_from_512() {
    SRC_PNG="$1"
    OUT_ICNS="$2"
    BASE="$(basename "$OUT_ICNS" .icns)"
    SET="$WORK_DIR/iconsets/${BASE}.iconset"
    rm -rf "$SET"
    mkdir -p "$SET"

    cp "$SRC_PNG" "$SET/icon_256x256@2x.png"
    cp "$SRC_PNG" "$SET/icon_512x512.png"
    sips -z 256 256 "$SRC_PNG" --out "$SET/icon_256x256.png" >/dev/null
    cp "$SET/icon_256x256.png" "$SET/icon_128x128@2x.png"
    sips -z 128 128 "$SRC_PNG" --out "$SET/icon_128x128.png" >/dev/null
    sips -z 64  64  "$SRC_PNG" --out "$SET/icon_32x32@2x.png" >/dev/null
    sips -z 32  32  "$SRC_PNG" --out "$SET/icon_32x32.png" >/dev/null
    cp "$SET/icon_32x32.png" "$SET/icon_16x16@2x.png"
    sips -z 16  16  "$SRC_PNG" --out "$SET/icon_16x16.png" >/dev/null

    iconutil -c icns "$SET" -o "$OUT_ICNS"
}

# 4. Render AppIcon.icon (full-bleed; macOS applies its own 412x412@(50,50) app grid)
#    and all 37 Tile*.icon (framed to 412x412@(50,50) so they match AppIcon exactly!)
render_one_icon() {
    ICON_BUNDLE="$1"
    PAD_TO_APP_GRID="$2"
    BASE="$(basename "$ICON_BUNDLE" .icon)"
    TMP_PNG="$WORK_DIR/iconsets/${BASE}_512.png"
    FINAL_PNG="$WORK_DIR/iconsets/${BASE}_final.png"

    "$ICTOOL" "$ICON_BUNDLE" \
        --export-image --output-file "$TMP_PNG" \
        --platform macOS --rendition Default --width 256 --height 256 --scale 2 >/dev/null

    if [ "$PAD_TO_APP_GRID" = "1" ]; then
        "$PAD_HELPER" "$TMP_PNG" "$FINAL_PNG"
        make_icns_from_512 "$FINAL_PNG" "$APP_RES/${BASE}.icns"
        rm -f "$TMP_PNG" "$FINAL_PNG"
    else
        make_icns_from_512 "$TMP_PNG" "$APP_RES/${BASE}.icns"
        rm -f "$TMP_PNG"
    fi
}

render_one_icon "$RES_SRC/AppIcon.icon" 0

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

echo "Compiled Assets.car + Shift-key AppIcon.icns + 37 shiny red glass Tile*.icns into $APP_RES"
