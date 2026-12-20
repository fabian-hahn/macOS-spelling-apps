APP_BUNDLE = build/Xmas 2026.app
DMG_OUT = build/Frohe-Weihnachten.dmg
# Signing (optional): "make dmg" signs with an auto-detected "Developer ID Application" certificate;
# "make notarize" (extra step, release only) uploads the DMG to Apple and staples the ticket.
# One-time: xcrun notarytool store-credentials xmas2026 --apple-id <id> --team-id <team>
SIGN_ID ?= $(shell security find-identity -v -p codesigning 2>/dev/null | sed -n 's/.*"\(Developer ID Application:[^"]*\)".*/\1/p' | head -1)
NOTARY_PROFILE ?= xmas2026
LSREGISTER = /System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister

.PHONY: all app icons register tiles dmg notarize regen-icons clean

all: app icons
	@echo "Built $(APP_BUNDLE)"

app:
	@mkdir -p "$(APP_BUNDLE)/Contents/MacOS" "$(APP_BUNDLE)/Contents/Resources"
	clang -O2 -Wall -Wextra -fno-objc-arc -arch arm64 -arch x86_64 -mmacosx-version-min=10.13 main.m -o "$(APP_BUNDLE)/Contents/MacOS/Xmas2026" -framework Cocoa
	cp Info.plist "$(APP_BUNDLE)/Contents/Info.plist"
	printf 'APPLDLET' > "$(APP_BUNDLE)/Contents/PkgInfo"

icons: app
	sh scripts/build_tiles.sh Resources build/work "$(APP_BUNDLE)/Contents/Resources"

regen-icons:
	@mkdir -p build
	clang -fobjc-arc -O2 -Wall -Wextra scripts/generate_tiles.m -o build/generate_tiles -framework Cocoa -framework CoreText
	./build/generate_tiles Resources

register: all
	$(LSREGISTER) -f "$(APP_BUNDLE)"
	@echo "Registered $(APP_BUNDLE) with LaunchServices"

tiles: register
	@mkdir -p build/sample-tiles
	@for c in A B C D E F G H I J K L M N O P Q R S T U V W X Y Z 0 1 2 3 4 5 6 7 8 9; do \
		touch "build/sample-tiles/$$c.$$c_"; \
		SetFile -a E "build/sample-tiles/$$c.$$c_" 2>/dev/null || true; \
	done
	@touch "build/sample-tiles/dot.dot_" "build/sample-tiles/comma.komma_" "build/sample-tiles/excl.!_" "build/sample-tiles/dash.enhyp_" "build/sample-tiles/AE.AE_" "build/sample-tiles/OE.OE_" "build/sample-tiles/UE.UE_" "build/sample-tiles/SZ.SZ_"
	@SetFile -a E "build/sample-tiles/dot.dot_" "build/sample-tiles/comma.komma_" "build/sample-tiles/excl.!_" "build/sample-tiles/dash.enhyp_" "build/sample-tiles/AE.AE_" "build/sample-tiles/OE.OE_" "build/sample-tiles/UE.UE_" "build/sample-tiles/SZ.SZ_" 2>/dev/null || true
	@echo "Created 44 sample tiles in build/sample-tiles/"

# The signature is kept out of git (public repo): without the file the card has no name.
SIGNATURE = $(wildcard Resources/signature.png)

build/xmas-bg.png: scripts/generate_xmas_bg.m $(SIGNATURE)
	@mkdir -p build
	clang -fobjc-arc -O2 -Wall -Wextra scripts/generate_xmas_bg.m -o build/generate_xmas_bg -framework Cocoa -framework CoreText
	./build/generate_xmas_bg build/xmas-bg.png $(SIGNATURE)

dmg: register build/xmas-bg.png
	clang -fobjc-arc -O2 -Wall -Wextra scripts/build_2027_dmg.m -o build/build_2027_dmg -framework Cocoa
	@if [ -n "$(SIGN_ID)" ]; then \
		echo "Signing app with $(SIGN_ID)"; \
		codesign --force --options runtime --timestamp --sign "$(SIGN_ID)" "$(APP_BUNDLE)" && \
		codesign --verify --strict --verbose=2 "$(APP_BUNDLE)"; \
	else echo "WARNING: no Developer ID Application certificate - app stays unsigned (Gatekeeper will block opening it)"; fi
	./build/build_2027_dmg "$(APP_BUNDLE)" build/xmas-bg.png "$(DMG_OUT)" build/work/VolumeIcon.icns
	@if [ -n "$(SIGN_ID)" ]; then \
		codesign --force --timestamp --sign "$(SIGN_ID)" "$(DMG_OUT)" && \
		echo "Signed $(DMG_OUT) (not notarized: run 'make notarize' before publishing)"; \
	fi

# Extra step, only for builds that leave this Mac: uploads the DMG to Apple's notary service
# (~2-5 min), staples the ticket and checks with Gatekeeper. Test builds skip it.
notarize:
	@test -f "$(DMG_OUT)" || { echo "ERROR: $(DMG_OUT) missing - run 'make dmg' first"; exit 1; }
	@test -n "$(SIGN_ID)" || { echo "ERROR: no Developer ID Application certificate in the keychain"; exit 1; }
	@xcrun notarytool history --keychain-profile "$(NOTARY_PROFILE)" >/dev/null 2>&1 || \
		{ echo "ERROR: notarytool profile '$(NOTARY_PROFILE)' missing"; exit 1; }
	@echo "Uploading $(DMG_OUT) to Apple's notary service (usually 1-5 min)..."
	xcrun notarytool submit "$(DMG_OUT)" --keychain-profile "$(NOTARY_PROFILE)" --wait
	xcrun stapler staple "$(DMG_OUT)"
	spctl -a -vvv -t open --context context:primary-signature "$(DMG_OUT)"

clean:
	rm -rf build
