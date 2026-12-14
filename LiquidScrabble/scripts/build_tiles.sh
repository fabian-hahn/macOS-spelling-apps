#!/bin/sh
set -eu

RES_SRC="$1"
WORK_DIR="$2"
APP_RES="$3"

ICTOOL="/Applications/Xcode.app/Contents/Applications/Icon Composer.app/Contents/Executables/ictool"
mkdir -p "$WORK_DIR/actool" "$WORK_DIR/iconsets" "$APP_RES"

# 1. Compile all 27 .icon bundles (AppIcon.icon + TileA.icon..TileZ.icon) into Assets.car
xcrun actool \
    "$RES_SRC"/AppIcon.icon "$RES_SRC"/Tile*.icon \
    --compile "$WORK_DIR/actool" \
    --app-icon AppIcon \
    --output-partial-info-plist "$WORK_DIR/actool/partial-info.plist" \
    --platform macosx \
    --minimum-deployment-target 11.0 >/dev/null

cp "$WORK_DIR/actool/Assets.car" "$APP_RES/Assets.car"
if [ -f "$WORK_DIR/actool/AppIcon.icns" ]; then
    cp "$WORK_DIR/actool/AppIcon.icns" "$APP_RES/AppIcon.icns"
fi

# 2. Render each TileA.icon .. TileZ.icon via ictool (Liquid Glass renderer!) into full-size .icns
render_one_tile() {
    ICON_BUNDLE="$1"
    BASE="$(basename "$ICON_BUNDLE" .icon)"
    SET="$WORK_DIR/iconsets/${BASE}.iconset"
    rm -rf "$SET"
    mkdir -p "$SET"

    # Render master 512px Liquid Glass PNG via ictool, then cleanly scale into iconset sizes
    "$ICTOOL" "$ICON_BUNDLE" \
        --export-image --output-file "$SET/icon_256x256@2x.png" \
        --platform macOS --rendition Default --width 256 --height 256 --scale 2 >/dev/null

    cp "$SET/icon_256x256@2x.png" "$SET/icon_512x512.png"
    sips -z 256 256 "$SET/icon_256x256@2x.png" --out "$SET/icon_256x256.png" >/dev/null
    cp "$SET/icon_256x256.png" "$SET/icon_128x128@2x.png"
    sips -z 128 128 "$SET/icon_256x256@2x.png" --out "$SET/icon_128x128.png" >/dev/null
    sips -z 64  64  "$SET/icon_256x256@2x.png" --out "$SET/icon_32x32@2x.png" >/dev/null
    sips -z 32  32  "$SET/icon_256x256@2x.png" --out "$SET/icon_32x32.png" >/dev/null
    cp "$SET/icon_32x32.png" "$SET/icon_16x16@2x.png"
    sips -z 16  16  "$SET/icon_256x256@2x.png" --out "$SET/icon_16x16.png" >/dev/null

    iconutil -c icns "$SET" -o "$APP_RES/${BASE}.icns"
}

# Run 6 tiles at a time in parallel so all 26 finish in a few seconds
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

echo "Compiled Assets.car + 36 Liquid Glass Tile*.icns into $APP_RES"
