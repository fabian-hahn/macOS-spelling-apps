APP_NAME = LiquidScrabble
APP_BUNDLE = build/$(APP_NAME).app
APP_BIN = $(APP_BUNDLE)/Contents/MacOS/$(APP_NAME)
APP_RES = $(APP_BUNDLE)/Contents/Resources
DMG_OUT = build/LiquidScrabble-2027.dmg
LSREGISTER = /System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister

.PHONY: all register tiles dmg regen-icons clean

all: $(APP_BIN) $(APP_RES)/Assets.car
	@echo "Built $(APP_BUNDLE)"

$(APP_BIN): main.m Info.plist
	@mkdir -p $(APP_BUNDLE)/Contents/MacOS $(APP_RES)
	clang -O2 -Wall -Wextra -fno-objc-arc main.m -o $(APP_BIN) -framework Cocoa
	cp Info.plist $(APP_BUNDLE)/Contents/Info.plist
	printf 'APPLLSCR' > $(APP_BUNDLE)/Contents/PkgInfo

$(APP_RES)/Assets.car: Resources/AppIcon.icon/icon.json scripts/build_tiles.sh
	@mkdir -p $(APP_RES)
	sh scripts/build_tiles.sh Resources build/work $(APP_RES)

regen-icons:
	@mkdir -p build
	clang -fobjc-arc -O2 -Wall -Wextra scripts/generate_tiles.m -o build/generate_tiles -framework Cocoa -framework CoreText
	./build/generate_tiles Resources

register: all
	$(LSREGISTER) -f $(APP_BUNDLE)
	@echo "Registered $(APP_BUNDLE) with LaunchServices"

tiles: register
	@mkdir -p build/sample-tiles
	@for c in A B C D E F G H I J K L M N O P Q R S T U V W X Y Z 0 1 2 3 4 5 6 7 8 9; do \
		touch "build/sample-tiles/$$c.-$$c"; \
		SetFile -a E "build/sample-tiles/$$c.-$$c" 2>/dev/null || true; \
	done
	@echo "Created 36 sample tiles in build/sample-tiles/"

dmg: register
	clang -fobjc-arc -O2 -Wall -Wextra scripts/build_2027_dmg.m -o build/build_2027_dmg -framework Cocoa
	./build/build_2027_dmg $(APP_BUNDLE) Resources/wood-table-bg.png $(DMG_OUT)

clean:
	rm -rf build
