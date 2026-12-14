#!/bin/sh
set -eu

RES_SRC="$1"
WORK_DIR="$2"
APP_RES="$3"

ICTOOL="/Applications/Xcode.app/Contents/Applications/Icon Composer.app/Contents/Executables/ictool"
mkdir -p "$WORK_DIR/actool" "$WORK_DIR/iconsets" "$APP_RES"

# 1. Compile all 36 Tile*.icon bundles into Assets.car (omit AppIcon from Assets.car so Finder
#    uses our truly transparent GhostAppIcon AppIcon.icns without adding an opaque Liquid Glass squircle!)
xcrun actool \
    "$RES_SRC"/Tile*.icon \
    --compile "$WORK_DIR/actool" \
    --output-partial-info-plist "$WORK_DIR/actool/partial-info.plist" \
    --platform macosx \
    --minimum-deployment-target 11.0 >/dev/null

if [ -f "$WORK_DIR/actool/Assets.car" ]; then
    cp "$WORK_DIR/actool/Assets.car" "$APP_RES/Assets.car"
fi

# 2. Build the almost-invisible transparent AppIcon.icns directly from GhostAppIcon512.png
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

make_icns_from_512 "$RES_SRC/GhostAppIcon512.png" "$APP_RES/AppIcon.icns"

# 3. Render all 36 single-layer shiny red glass tiles via ictool into Tile*.icns
render_one_tile() {
    ICON_BUNDLE="$1"
    BASE="$(basename "$ICON_BUNDLE" .icon)"
    TMP_PNG="$WORK_DIR/iconsets/${BASE}_512.png"

    "$ICTOOL" "$ICON_BUNDLE" \
        --export-image --output-file "$TMP_PNG" \
        --platform macOS --rendition Default --width 256 --height 256 --scale 2 >/dev/null

    make_icns_from_512 "$TMP_PNG" "$APP_RES/${BASE}.icns"
    rm -f "$TMP_PNG"
}

PIDS=""
COUNT=0
for b in "$RES_SRC"/Tile*.icon; do
    render_one_tile "$b" &
    PIDS="$PIDS $!"
    COUNT=$((COUNT + 1))
    if [ $((COUNT % 6)) -eq 0 ]; then
        for p in $PIDS; do wait "$p"; done
        PIDS=""
    fi
done
for p in $PIDS; do wait "$p"; done

echo "Compiled Assets.car + transparent AppIcon.icns + 36 shiny red glass Tile*.icns into $APP_RES"
