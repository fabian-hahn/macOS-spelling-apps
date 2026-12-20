# Top-level Makefile for macOS-spelling-apps
#
# Targets:
#   make           - Build & register all 3 macOS spelling apps
#   make dmg       - Build all 3 2027 DMG disk images
#   make notarize  - Upload the Xmas 2026 DMG to Apple's notary service + staple (extra step, release only)
#   make release   - Build all 3 DMGs, notarize Xmas 2026 and overwrite the single rolling GitHub Release
#   make clean     - Clean all build directories

RELEASE_TAG ?= latest
RELEASE_TITLE ?= macOS Spelling Apps (2027)
RELEASE_NOTES ?= Rolling release containing TypeIconScrabble, LiquidScrabble, and Xmas 2026 (Document Letters) DMGs.

DMG_1 = TypeIconScrabble/build/TypeIconScrabble-2027.dmg
DMG_2 = LiquidScrabble/build/LiquidScrabble-2027.dmg
DMG_3 = DocumentLetters/build/Frohe-Weihnachten.dmg

.PHONY: all dmg notarize release publish-release clean

all:
	$(MAKE) -C TypeIconScrabble register
	$(MAKE) -C LiquidScrabble register
	$(MAKE) -C DocumentLetters register

dmg:
	$(MAKE) -C TypeIconScrabble dmg
	$(MAKE) -C LiquidScrabble dmg
	$(MAKE) -C DocumentLetters dmg

notarize:
	$(MAKE) -C DocumentLetters notarize

# Deletes any existing GitHub Releases (no old versions kept) and publishes the 3 fresh DMGs under $(RELEASE_TAG).
release: dmg notarize publish-release

publish-release:
	@xcrun stapler validate -q "$(DMG_3)" || { echo "ERROR: $(DMG_3) is not notarized - run 'make notarize' first"; exit 1; }
	@set -eu; \
	for old_tag in $$(gh release list --limit 100 --json tagName -q '.[].tagName'); do \
		echo "Removing previous release $$old_tag..."; \
		gh release delete "$$old_tag" --yes --cleanup-tag; \
	done; \
	gh release create "$(RELEASE_TAG)" \
		"$(DMG_1)" \
		"$(DMG_2)" \
		"$(DMG_3)" \
		--title "$(RELEASE_TITLE)" \
		--notes "$(RELEASE_NOTES)" \
		--latest

clean:
	$(MAKE) -C TypeIconScrabble clean
	$(MAKE) -C LiquidScrabble clean
	$(MAKE) -C DocumentLetters clean
