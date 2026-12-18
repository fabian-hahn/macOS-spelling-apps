# AGENTS.md — `macOS-spelling-apps`

Handoff & technical knowledge base for [`fabian-hahn/macOS-spelling-apps`](https://github.com/fabian-hahn/macOS-spelling-apps).
Captures every architectural decision, macOS Finder / Icon Composer / LaunchServices gotcha, and exact build/release command learned while building these apps and their custom-styled DMG disk images.

---

## 1. Project Concept & Repository Rules

- **Goal:** Minimal macOS `.app` bundles that each register 36–37 custom document file extensions (`A–Z`, `0–9`, plus `.` in `Document Letters`) so empty files with hidden extensions act as draggable visual letter tiles in Finder and inside custom-styled DMG windows.
- **GitHub Repo:** `https://github.com/fabian-hahn/macOS-spelling-apps` (public, default branch `main`).
- **README Policy:** Do **not** auto-generate `README.md` unless explicitly asked — the owner plans to author `README.md` manually later.
- **GitHub Releases Policy:** Always maintain **one rolling release** (`latest`) containing **strictly the 3 `.dmg` files** — delete all previous releases/tags before publishing so no old versions accumulate (`make release`).

---

## 2. The Three Apps & Current State

| App | Bundle Path | Bundle ID | Extensions | Icon Strategy | DMG Layout & Background |
|---|---|---|---|---|---|
| **TypeIconScrabble** | `TypeIconScrabble/build/TypeIconScrabble.app` | `de.iconviewer.typeiconscrabble` | `.A-`..`.Z-`, `.0-`..`.9-` | **Zero pixel assets.** Documents use `UTTypeIconText` + `UTTypeSymbolName` + `ISDocumentIconConfiguration.ISSymbolName` (36 distinct SF Symbols). App icon uses `CFBundleIcons.ISGraphicIconConfiguration.ISSymbolName = "puzzlepiece.fill"` (no background/text → macOS renders default System Blue Liquid Glass squircle). | Plain Finder window (`920×540`), `2 0 2 7` top-center, 3 rows `A–Z` bottom, app bottom-left. |
| **LiquidScrabble** | `LiquidScrabble/build/LiquidScrabble.app` | `de.iconviewer.liquidscrabble` | `.-A`..`.-Z`, `.-0`..`.-9` | **Multi-layer Liquid Glass `.icon` bundles** (`AppIcon.icon` + 36 `Tile*.icon`): wood tile + rounded glass layer + CoreText-outlined SF Pro Bold SVG glyph. Compiled via `actool` into `Assets.car` + rendered via `ictool` to `.icns`. | Uniform seamless dark walnut wood (`wood-table-bg.png`), `860×540`, app top-left, `2 0 2 7` top-center, 3 rows `A–Z` bottom. |
| **Document Letters** | `DocumentLetters/build/Document Letters.app` | `de.iconviewer.documentletters` | `._A`..`._Z`, `._0`..`._9`, `._-` (period `.`) | **Single-layer shiny ruby-red glass `.icon` bundles** (37 `Tile*.icon` + Shift-key `AppIcon.icon`) with CoreText-outlined SF Pro Bold white glyphs. All 37 `Tile*.icns` are padded to macOS's `412×412 @ (50,50)` app-icon grid so tiles match the Shift app icon size. | Huge uniform light wood (`3400×2200`, `light-wood-bg.png`), `960×664`: `DASBURO.COM` top row (first 7 letters tagged with 7 Finder color labels), `2 0 2 7` centered beneath, generous wood gap, German **QWERTZ** keyboard (`Q..P`, `A..L`, `[Shift App] Y..M`). Period tile is NOT on the keyboard (only in `DASBURO.COM`). |

> **Important status difference across the 3 DMG builders:**
> `DocumentLetters/scripts/build_2027_dmg.m` has all the **latest Finder/DMG reliability fixes** (`tell disk volName` → `container window`, binary `.DS_Store` `vstl='icnv'` injection via `-nobrowse` remount, and `bless --folder ... --openfolder ...`).
> `LiquidScrabble/scripts/build_2027_dmg.m` and `TypeIconScrabble/scripts/build_2027_dmg.m` still use the older `open volAlias / front Finder window` pattern and do **not** yet have `vstl='icnv'` injection or `bless --openfolder` — porting those improvements over is an easy first win.

---

## 3. Design Decisions & Technical Lessons Learned

### 3.1 File Extension Naming & Collisions
- **macOS extensions are case-insensitive** in LaunchServices (`CFBundleTypeExtensions` / `UTTypeTagSpecification`).
- Common short extensions like `.aa`–`.zz` and `.aaa`–`.zzz` **collide with existing system or third-party UTIs** (e.g., `.aa` is already registered).
- **Decision:** Use punctuation-delimited extensions that don't collide:
  - `TypeIconScrabble`: `.A-`..`.Z-`, `.0-`..`.9-`
  - `LiquidScrabble`: `.-A`..`.-Z`, `.-0`..`.-9`
  - `Document Letters`: `._A`..`._Z`, `._0`..`._9`, `._-` (period)

### 3.2 Invisible Filenames & Hiding Extensions
- macOS has **no per-folder "hide extensions" setting** — hiding extensions is controlled by:
  1. Per-file flag `NSFileExtensionHidden = @YES` (or `SetFile -a E <file>`), **and**
  2. The global user Finder preference *"Show all filename extensions"* (which overrides per-file hiding if enabled by the user).
- To give every tile in the same folder a unique, invisible display name:
  - Each file's stem is `1..N` Unicode **Hair Space** characters (`\u200A`), followed by `.ext` (e.g. `"\u200A\u200A\u200A._S"`).
  - Because every extension has exact length 2 (`_A`, `A-`, `-A`), the total filename length encodes the 1-based tile index directly: `idx = (length of s) - 3` in AppleScript, letting the styling script map each file unambiguously to its `{x, y}` coordinate!
  - *(Caution: if you ever change extension length, update `(length of s) - 3` in AppleScript accordingly!)*

### 3.3 Icon Composer (`.icon`) & Liquid Glass Behavior
- **No native text layers exist** in Liquid Glass / Icon Composer `.icon` bundles — all letters are compiled as vector `<path>` SVGs.
  - `generate_tiles.m` uses `CoreText` (`CTFontCreatePathForGlyph` on `[NSFont systemFontOfSize:weight:NSFontWeightBold]` = real Apple SF Pro Bold) to outline each character into centered `1024×1024` SVG paths (remembering to Y-flip `1024.0 - y`).
- **App Icon vs. Document Icon Sizing Mismatch (Critical!):**
  - On macOS, `.app` icons are automatically inset by macOS into a `412×412 @ (50, 50)` grid inside `512×512` with an OS drop shadow, whereas custom document `.icns` files render full-bleed (`512×512`).
  - Left unadjusted, the `.app` icon looks ~20% smaller than adjacent document tiles!
  - **Fix (`DocumentLetters/scripts/build_tiles.sh`):** Keep `AppIcon.icns` full-bleed (let macOS frame it), and run the inline `pad_tile` helper on all 37 `Tile*.icns` to draw each `512×512` `ictool` render into `NSMakeRect(50.0, 50.0, 412.0, 412.0)` inside `512×512` with matching drop shadow (`alpha 0.28`, offset `(0, -4)`, blur `7.0`).
  - **Transparent App Icon doesn't work well:** Attempting an almost-invisible transparent app icon looked awkward in Finder; replacing it with a matching red glass **Shift key** icon placed left of `Y` on the QWERTZ keyboard worked much better.
- **Pixel-less System Icons (`TypeIconScrabble`):**
  - `UTTypeIconText` alone produced weak/inconsistent document icons; adding `UTTypeSymbolName` + `ISDocumentIconConfiguration.ISSymbolName` + `UTTypeIconText` produces crisp vector document icons.
  - In Finder Icon View on macOS 26, the SF Symbol starts rendering cleanly above ~70% icon zoom.
  - `CFBundleIcons` → `ISGraphicIconConfiguration` → `ISSymbolName` (without background color or text) causes macOS 26 to render a default System Blue Liquid Glass app squircle.
- **macOS Icon Cache Caveat:**
  - Rebuilding an app with resized icons on the same Mac can leave individual tiles (e.g., `M` or `Shift`) stuck at stale sizes due to aggressive LaunchServices / IconServices caching. Always test final DMGs on a clean Mac or after flushing icon caches (commands below).

### 3.4 Finder DMG Background Images
- **Finder tiles/repeats** window background images whenever the window is resized larger than the image — any vignette, border, or gradient creates ugly visible seams/gaps.
- **Decision:** Generate a large (`3400×2200`) completely **uniform, tileable** wood grain texture (`light-wood-bg.png` / `wood-table-bg.png`) and store it inside the DMG at `.background/wood.png`.

### 3.5 Finder DMG `.DS_Store` & Auto-Open Gotchas (Very Important!)
We hit and solved **four separate macOS Finder/DMG bugs** in `DocumentLetters/scripts/build_2027_dmg.m`:

1. **`front Finder window` targets the wrong window:**
   - Opening a volume via `open volAlias` and styling `front Finder window` can silently style whatever other Finder window happened to be frontmost.
   - **Fix:** Target the volume explicitly:
     ```applescript
     tell application "Finder"
       tell disk "Document Letters 2027"
         open
         delay 1.2
         set w to container window
         ...
       end tell
     end tell
     ```
2. **DMG forgets Icon View and opens in List View:**
   - AppleScript `set current view of w to icon view` does **not** reliably write the `vstl = 'icnv'` ("Always open in Icon View") record into `.DS_Store`, so users whose Finder defaults to List/Column View see a list instead of the tile layout.
   - **Fix (`injectVstlIconView()` in `DocumentLetters/scripts/build_2027_dmg.m`):**
     1. After AppleScript closes the window, `sync` and `hdiutil detach` so Finder flushes `.DS_Store`.
     2. Remount with `-nobrowse` (`hdiutil attach -readwrite -noverify -noautoopen -nobrowse`) so Finder does **not** touch or overwrite `.DS_Store`.
     3. Parse the `Bud1` `.DS_Store` B-tree, locate the `(".", "vSrn", "long", 4B)` leaf record, and binary-insert the 18-byte `(".", "vstl", "type", "icnv")` record immediately after it (verifying 18 trailing zero bytes in the leaf block, then incrementing both the leaf record count and the `DSDB` total record count).
3. **Double-clicking the DMG mounts it without opening the window:**
   - **Fix:** While mounted `-nobrowse`, run:
     ```sh
     bless --folder "/Volumes/Document Letters 2027" --openfolder "/Volumes/Document Letters 2027"
     ```
     before final `sync`, `hdiutil detach`, and `hdiutil convert -format UDZO`.
4. **Finder Color Tags (`label index`) on `DASBURO`:**
   - AppleScript `set label index of item s of volAlias to <N>` writes classic Finder tag dots:
     `2` = Red (`D`), `1` = Orange (`A`), `3` = Yellow (`S`), `6` = Green (`B`), `4` = Blue (`U`), `5` = Purple (`R`), `7` = Gray (`O`).
5. **RW DMG temp image size:**
   - Must have enough free space for `.app` + `Assets.car` + 37 `.icns` + wood PNG + `.DS_Store`: `250m` (`DocumentLetters`), `120m` (`LiquidScrabble`), `20m` (`TypeIconScrabble`). Final `UDZO` (`zlib-level=9`) compresses tightly.
6. **Note on Finder "Snap to Grid":**
   - Setting `arrangement of opts to snap to grid` fights custom staggered keyboard/banner pixel coordinates; always use `set arrangement of opts to not arranged` for custom DMG layouts.

---

## 4. Directory Layout

```text
/Users/fh/macOS-spelling-apps/
├── Makefile                                  # Top-level build, dmg, rolling GitHub release
├── AGENTS.md                                 # This file
├── TypeIconScrabble/
│   ├── Makefile
│   ├── Info.plist                            # 36 UTExportedTypeDeclarations + SF Symbols + ISGraphicIconConfiguration
│   ├── main.m                                # Minimal Cocoa app stub
│   └── scripts/build_2027_dmg.m
├── LiquidScrabble/
│   ├── Makefile
│   ├── Info.plist
│   ├── main.m
│   ├── Resources/
│   │   ├── AppIcon.icon/ + Tile[A-Z0-9].icon/
│   │   └── wood-table-bg.png
│   └── scripts/
│       ├── generate_tiles.m                  # CoreText SF Pro Bold SVG + .icon + wood PNG generator
│       ├── build_tiles.sh                    # actool + ictool + iconutil pipeline
│       └── build_2027_dmg.m
└── DocumentLetters/
    ├── Makefile
    ├── Info.plist
    ├── main.m
    ├── Resources/
    │   ├── AppIcon.icon/ (Shift key) + Tile[A-Z0-9].icon/ + TileDot.icon/
    │   └── light-wood-bg.png                 # 3400x2200 uniform light wood
    └── scripts/
        ├── generate_tiles.m                  # CoreText SF Pro Bold SVG + red glass .icon + light wood generator
        ├── build_tiles.sh                    # actool + ictool + 412x412@(50,50) pad_tile + iconutil
        └── build_2027_dmg.m                  # DASBURO.COM + 2027 + QWERTZ + vstl=icnv injection + bless
```

---

## 5. Exact Commands Reference

### Top-Level Workflow (run from `/Users/fh/macOS-spelling-apps`)
```sh
# Build & register all 3 apps with LaunchServices
make

# Build all 3 styled 2027 DMGs
make dmg

# Build all 3 DMGs and overwrite the single rolling GitHub Release (`latest`)
make release

# Publish existing built DMGs without rebuilding (deletes all old releases/tags first)
make publish-release

# Clean all build/ outputs
make clean
```

### Per-App Targets (run inside `TypeIconScrabble/`, `LiquidScrabble/`, or `DocumentLetters/`)
```sh
# Regenerate SVG/.icon bundles and wood background PNG (LiquidScrabble & DocumentLetters)
make regen-icons

# Compile Assets.car + .icns into the .app bundle
make icons      # (or `make` / `make all`)

# Build and force-register the .app with LaunchServices
make register

# Create sample tile files in build/sample-tiles/ (with SetFile -a E hidden extensions)
make tiles

# Build the styled 2027 DMG
make dmg
```

### Icon Composer (`actool` & `ictool`) Commands
```sh
# Compile .icon bundles into macOS Assets.car
xcrun actool Resources/AppIcon.icon Resources/Tile*.icon \
  --compile build/work/actool \
  --output-partial-info-plist build/work/actool/partial-info.plist \
  --app-icon AppIcon \
  --platform macosx \
  --minimum-deployment-target 11.0

# Export 512x512 (256@2x) Default macOS PNG from an Icon Composer .icon bundle
"/Applications/Xcode.app/Contents/Applications/Icon Composer.app/Contents/Executables/ictool" \
  Resources/TileA.icon \
  --export-image --output-file /tmp/TileA.png \
  --platform macOS --rendition Default --width 256 --height 256 --scale 2
```

### LaunchServices Registration & Icon Cache Debugging
```sh
LSREGISTER=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister

# Force-register a built app bundle
"$LSREGISTER" -f "DocumentLetters/build/Document Letters.app"

# Inspect what LaunchServices knows about an extension or app
"$LSREGISTER" -dump | grep -A 15 -i "documentletters"

# Reset icon caches if Finder displays stale tile sizes (requires sudo for system store, or reboot/test on clean Mac)
rm -rf ~/Library/Caches/com.apple.iconservices.store
sudo rm -rf /Library/Caches/com.apple.iconservices.store
killall Finder Dock
```

### DMG Creation, `.DS_Store` Inspection & Blessing
```sh
# Mount a built DMG read-only without auto-opening to inspect contents
hdiutil attach -readonly -noverify -noautoopen DocumentLetters/build/DocumentLetters-2027.dmg

# Verify `vstl` ('icnv') record is present inside the mounted DMG's .DS_Store
xxd "/Volumes/Document Letters 2027/.DS_Store" | grep -E "vstl|icnv|vSrn"

# Verify hidden extension flag on tile files
GetFileInfo "/Volumes/Document Letters 2027/"*._D

# Detach
hdiutil detach "/Volumes/Document Letters 2027"
```

### GitHub Release Management (`gh`)
```sh
# Check current releases (should only ever be 1 release: `latest` with 3 DMGs)
gh release list
gh release view latest

# Manual rolling publish (same as `make publish-release`)
make release
```

---

## 6. Suggested Next Steps for a New Session

1. **Port DMG reliability fixes from `DocumentLetters` to `LiquidScrabble` and `TypeIconScrabble`:**
   - Replace `open volAlias` / `front Finder window` with `tell disk volName` → `set w to container window`.
   - Add `injectVstlIconView()` (`-nobrowse` remount + `vstl='icnv'` injection) and `bless --folder ... --openfolder ...` so all 3 DMGs reliably auto-open in Icon View.
2. **Factor shared DMG builder / `.DS_Store` helper:** Extract `injectVstlIconView` and common DMG creation logic into a shared header/script at repo root if expanding to more DMG themes or layouts.
3. **Verify on a clean macOS machine:** Test opening all 3 DMGs from the `latest` GitHub Release on a fresh Mac (where none of the apps were previously registered) to verify first-launch Finder view, auto-open, icon sizing parity (`AppIcon` vs `Tile*`), and extension hiding.
4. **Universal Binary builds (optional):** Currently each app compiles host-only (`clang main.m ...`). Add `-arch arm64 -arch x86_64` if distributing DMGs to Intel Macs too.
