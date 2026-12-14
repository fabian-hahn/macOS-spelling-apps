APP_BUNDLE = build/Document Letters.app
DMG_OUT = build/DocumentLetters-2027.dmg
LSREGISTER = /System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister

.PHONY: all app icons register tiles dmg regen-icons clean

all: app icons
	@echo "Built $(APP_BUNDLE)"

app:
	@mkdir -p "$(APP_BUNDLE)/Contents/MacOS" "$(APP_BUNDLE)/Contents/Resources"
	clang -O2 -Wall -Wextra -fno-objc-arc main.m -o "$(APP_BUNDLE)/Contents/MacOS/DocumentLetters" -framework Cocoa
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
		touch "build/sample-tiles/$$c._$$c"; \
		SetFile -a E "build/sample-tiles/$$c._$$c" 2>/dev/null || true; \
	done
	@touch "build/sample-tiles/dot._-"
	@SetFile -a E "build/sample-tiles/dot._-" 2>/dev/null || true
	@echo "Created 37 sample tiles in build/sample-tiles/"

dmg: register
	clang -fobjc-arc -O2 -Wall -Wextra scripts/build_2027_dmg.m -o build/build_2027_dmg -framework Cocoa
	./build/build_2027_dmg "$(APP_BUNDLE)" Resources/light-wood-bg.png "$(DMG_OUT)"

clean:
	rm -rf build
