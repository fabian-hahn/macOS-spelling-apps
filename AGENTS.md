# AGENTS.md — `macOS-spelling-apps`

Handoff & technical knowledge base for [`fabian-hahn/macOS-spelling-apps`](https://github.com/fabian-hahn/macOS-spelling-apps).
Captures every architectural decision, macOS Finder / Icon Composer / LaunchServices gotcha, and exact build/release command learned while building these apps and their custom-styled DMG disk images.

> **🎯 Current focus: `Document Letters` (`DocumentLetters/`).** It is the primary, actively developed app. `TypeIconScrabble` and `LiquidScrabble` are kept as reference/legacy: don't spend effort on them (e.g. porting DMG fixes) unless explicitly asked, but don't break their builds either.

---

## 1. Project Concept & Repository Rules

- **Goal:** Minimal macOS `.app` bundles that each register 36–37 custom document file extensions (`A–Z`, `0–9`, plus `.` in `Document Letters`) so empty files with hidden extensions act as draggable visual letter tiles in Finder and inside custom-styled DMG windows.
- **GitHub Repo:** `https://github.com/fabian-hahn/macOS-spelling-apps` (public, default branch `main`).
- **README Policy:** Do **not** auto-generate `README.md` unless explicitly asked — the owner plans to author `README.md` manually later.
- **GitHub Releases Policy:** Always maintain **one rolling release** (`latest`) containing **strictly the 3 `.dmg` files** — delete all previous releases/tags before publishing so no old versions accumulate (`make release`).

---

## 2. The Three Apps & Current State (Document Letters = primary)

| App | Bundle Path | Bundle ID | Extensions | Icon Strategy | DMG Layout & Background |
|---|---|---|---|---|---|
| **Document Letters** (ships as **Xmas 2026**) | `DocumentLetters/build/Xmas 2026.app` | `com.effhaa.xmas2026` (UTIs: `com.effhaa.xmas2026.tile.*`) | `._A`..`._Z`, `._0`..`._9`, `._-` (period `.`), `._!` (exclamation) | **Dark-red Liquid Glass keycaps** (38 `Tile*.icon` + Shift-key `AppIcon.icon`): darker-red gradient icon fill + full-bleed non-glass `KeycapShade.svg` (polished sheen, dish, lower lip) + white **Fira Code Bold** glyph as a Liquid Glass layer. Single edge (no own rounded rect/stroke → the icon mask is the only outline). All `.icns` padded to the `412×412 @ (50,50)` grid. **No `Assets.car`** — `.icns` only (max 256 px), see §3.6. | `1160×664` window on `build/xmas-bg.png` (3400×2200, generated from `light-wood-bg.png` by `generate_xmas_bg.m`): large Christmas tree on the left (~1/3 cut off), German-style presents under it, sled + candy canes + Zimtsterne scattered. Top row `HAPPY 2027!` (half-step word gap), German **QWERTZ** keyboard (`Q..P`, `A..L`, `[Shift App] Y..M`) centered at x=730 right of the tree. `.` and `!` are not on the keyboard. |
| **TypeIconScrabble** | `TypeIconScrabble/build/TypeIconScrabble.app` | `de.iconviewer.typeiconscrabble` | `.A-`..`.Z-`, `.0-`..`.9-` | **Zero pixel assets.** Documents use `UTTypeIconText` + `UTTypeSymbolName` + `ISDocumentIconConfiguration.ISSymbolName` (36 distinct SF Symbols). App icon uses `CFBundleIcons.ISGraphicIconConfiguration.ISSymbolName = "puzzlepiece.fill"` (no background/text → macOS renders default System Blue Liquid Glass squircle). | Plain Finder window (`920×540`), `2 0 2 7` top-center, 3 rows `A–Z` bottom, app bottom-left. |
| **LiquidScrabble** | `LiquidScrabble/build/LiquidScrabble.app` | `de.iconviewer.liquidscrabble` | `.-A`..`.-Z`, `.-0`..`.-9` | **Multi-layer Liquid Glass `.icon` bundles** (`AppIcon.icon` + 36 `Tile*.icon`): wood tile + rounded glass layer + CoreText-outlined SF Pro Bold SVG glyph. Compiled via `actool` into `Assets.car` + rendered via `ictool` to `.icns`. | Uniform seamless dark walnut wood (`wood-table-bg.png`), `860×540`, app top-left, `2 0 2 7` top-center, 3 rows `A–Z` bottom. |

> **Important status difference across the 3 DMG builders:**
> `DocumentLetters/scripts/build_2027_dmg.m` has all the **latest Finder/DMG reliability fixes** (`tell disk volName` → `container window`, binary `.DS_Store` `vstl='icnv'` injection via `-nobrowse` remount, and `bless --folder ... --openfolder ...`).
> `LiquidScrabble/scripts/build_2027_dmg.m` and `TypeIconScrabble/scripts/build_2027_dmg.m` still use the older `open volAlias / front Finder window` pattern and do **not** yet have `vstl='icnv'` injection or `bless --openfolder`. Porting is **deprioritized** while the focus is Document Letters.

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
  - `DocumentLetters/scripts/generate_tiles.m` uses `CoreText` (`CTFontCreatePathForGlyph` on `FiraCode-Bold`, falling back to SF Pro Bold with a warning if the font is not installed) to outline each character into `1024×1024` SVG paths (Y-flip `1024.0 - y`). Horizontal centering uses the glyph bbox; vertical placement centers the font's **cap height**, so `.` sits on the baseline and `!` spans cap height. Fira Code is SIL OFL, so embedding outlines is fine. Its `0` is slashed by design.
  - **Avoid double edges:** any layer that draws its own rounded rect/rim inside the icon creates a second outline next to the icon mask. Keep body shading full-bleed and let the icon `fill` + mask define the single edge.
  - LiquidScrabble/TypeIconScrabble still use SF Pro Bold.
- **App Icon vs. Document Icon Sizing Mismatch (Critical!):**
  - On macOS, `.app` icons are automatically inset by macOS into a `412×412 @ (50, 50)` grid inside `512×512` with an OS drop shadow, whereas custom document `.icns` files render full-bleed (`512×512`).
  - Left unadjusted, the `.app` icon looks ~20% smaller than adjacent document tiles!
  - **Fix (`DocumentLetters/scripts/build_tiles.sh`):** Run the inline `pad_tile` helper on `AppIcon` **and** all 37 tiles (since Assets.car was dropped, the app icon comes from `AppIcon.icns` and needs the same framing) to draw each `512×512` `ictool` render into `NSMakeRect(50.0, 50.0, 412.0, 412.0)` inside `512×512` with matching drop shadow (`alpha 0.28`, offset `(0, -4)`, blur `7.0`).
  - **Transparent App Icon doesn't work well:** Attempting an almost-invisible transparent app icon looked awkward in Finder; replacing it with a matching red glass **Shift key** icon placed left of `Y` on the QWERTZ keyboard worked much better.
- **Pixel-less System Icons (`TypeIconScrabble`):**
  - `UTTypeIconText` alone produced weak/inconsistent document icons; adding `UTTypeSymbolName` + `ISDocumentIconConfiguration.ISSymbolName` + `UTTypeIconText` produces crisp vector document icons.
  - In Finder Icon View on macOS 26, the SF Symbol starts rendering cleanly above ~70% icon zoom.
  - `CFBundleIcons` → `ISGraphicIconConfiguration` → `ISSymbolName` (without background color or text) causes macOS 26 to render a default System Blue Liquid Glass app squircle.
- **macOS Icon Cache Caveat:**
  - Rebuilding an app with resized icons on the same Mac can leave individual tiles (e.g., `M` or `Shift`) stuck at stale sizes due to aggressive LaunchServices / IconServices caching. Always test final DMGs on a clean Mac or after flushing icon caches (commands below).

### 3.4 Finder DMG Background Images
- **Finder does not tile/repeat** the DMG window background (per owner): if the window is resized larger than the image, the area beyond it is empty. The background must therefore be **at least as large as a large monitor** — do **not** shrink it to save DMG size.
- **Decision:** Generate a large (`3400×2200`) completely **uniform** wood grain texture (`light-wood-bg.png` / `wood-table-bg.png`) and store it inside the DMG at `.background/wood.png`. Any themed background (e.g. Christmas) must keep this size.

### 3.5 Finder DMG `.DS_Store` & Auto-Open Gotchas (Very Important!)
We hit and solved **four separate macOS Finder/DMG bugs** in `DocumentLetters/scripts/build_2027_dmg.m`:

1. **`front Finder window` targets the wrong window:**
   - Opening a volume via `open volAlias` and styling `front Finder window` can silently style whatever other Finder window happened to be frontmost.
   - **Fix:** Target the volume explicitly:
     ```applescript
     tell application "Finder"
       tell disk "Xmas 2026"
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
     bless --folder "/Volumes/Xmas 2026" --openfolder "/Volumes/Xmas 2026"
     ```
     before final `sync`, `hdiutil detach`, and `hdiutil convert -format UDZO`.
4. **Finder Color Tags (`label index`)** (used on the former `DASBURO` banner, removed for the Xmas card):
   - AppleScript `set label index of item s of volAlias to <N>` writes classic Finder tag dots:
     `2` = Red, `1` = Orange, `3` = Yellow, `6` = Green, `4` = Blue, `5` = Purple, `7` = Gray.
5. **RW DMG temp image size:**
   - Must have enough free space for `.app` + 38 `.icns` + wood PNG + `.DS_Store`: `250m` (`DocumentLetters`), `120m` (`LiquidScrabble`), `20m` (`TypeIconScrabble`). Final `UDZO` (`zlib-level=9`) compresses tightly.
6. **Note on Finder "Snap to Grid":**
   - Setting `arrangement of opts to snap to grid` fights custom staggered keyboard/banner pixel coordinates; always use `set arrangement of opts to not arranged` for custom DMG layouts.

### 3.6 App Size: `.icns`-only Icons (Document Letters)
- The DMG was 24–25 MB; ~19 MB of that was the 37 tile `.icns` (each stored the 512 px PNG **twice**: `512x512` and `256x256@2x`), plus a 2 MB `AppIcon.icns` (1024 px, also duplicated) and a 1.9 MB `Assets.car` (only the Liquid Glass app icon — tiles were never in it).
- **Decisions (owner):** icon images are capped at **256 px** (tiles show at 78 pt = 156 px Retina in the DMG); the background stays full-size (§3.4).
- **Now:** every `.icns` tops out at `icon_256x256` / `icon_128x128@2x` (256 px), PNGs are losslessly recompressed with `oxipng --opt max --strip safe` (~-33%), and `Assets.car` + `CFBundleIconName` are removed so all macOS versions read `CFBundleIconFile` = `AppIcon.icns`. Result: app 23 MB → 3.3 MB, DMG 25.1 MB → **4.0 MB** (9.3 MB at the earlier 512 px cap).
- **Gotcha:** `iconutil` decodes and re-encodes PNGs, discarding `oxipng` gains → `scripts/repack_icns.py` puts the optimized PNG bytes back into the `.icns` after `iconutil`. `oxipng` is optional (`brew install oxipng`); without it the build still works, just larger.
- **Verified on macOS 26.5:** without `Assets.car`, the padded `AppIcon.icns` renders at the same size as the tiles and is **not** put into the grey Tahoe "legacy icon" squircle. Pre-Liquid-Glass macOS uses `CFBundleIconFile` natively; still verify on a clean Mac (§6).
- **If the Shift icon looks smaller than the tiles** after a rebuild: measured files are identical (206×206 opaque @ 25 px margin on a 256 canvas, also via `NSWorkspace iconForFile`), so it is a **stale IconServices cache** — flush it (§5) and reopen the DMG; confirmed fixed by owner on 2026-12-18.
- **Quick stale-cache test:** if Finder's icon view shows old tile artwork but **Get Info (⌘I)** on the same file shows the new icon, the build is correct and only Finder's cache is stale. Clearing `~/Library/Caches/com.apple.iconservices.store` alone is not enough (Finder kept old tiles; it can also hang briefly while icons rebuild); also clear the system store `/Library/Caches/com.apple.iconservices.store` (sudo) and restart `iconservicesd`/`iconservicesagent`, or simply reboot. New extensions (e.g. `._!`) and the app icon refresh immediately; recipients' Macs are unaffected.

### 3.7 Naming & Distribution (Xmas 2026 card)
- Source folder and scripts keep the `DocumentLetters` name; the **shipped** product is renamed: app `Xmas 2026.app` (executable `Xmas2026`, `CFBundleName`/`DisplayName` = `Xmas 2026`, bundle ID `com.effhaa.xmas2026`, UTIs `com.effhaa.xmas2026.tile.*`, kind strings `Xmas 2026 Letter A`…), DMG volume `Xmas 2026`, file `DocumentLetters/build/Xmas-2026.dmg`. File extensions (`._A`…) are unchanged.
- The DMG builder places the app via AppleScript `if s starts with "Xmas 2026"` — keep it in sync with the app name.
- After renaming, unregister stale LaunchServices entries (`lsregister -u <old path>` incl. `/Volumes/<old volume>/<old app>`, then `lsregister -gc`) so two type IDs don't claim the same extensions.
- **Bottom keyboard = drag-out letter palette, kept as-is (owner decision 2026-12-18):** recipients drag single tiles into their own Finder window. Repeated letters trigger Finder's "Replace / Keep both" dialog and copies keep visible names/extensions — accepted: recipients rename files themselves, and most users have filename extensions visible anyway. No duplicate tiles in the palette, no "message maker" app feature.
- **App window (`main.m`):** only one button, "Ordner mit allen Buchstaben öffnen" (Return), which creates `~/Desktop/Xmas2026-Tiles` with all 38 tiles (`A–Z`, `0–9`, `.`, `!`; visible `01`…`38` stems, hidden extensions). German app menu: Über Xmas 2026 (About panel text from `NSHumanReadableCopyright`), Ausblenden ⌘H, Beenden ⌘Q; Fenster menu: Schließen ⌘W, Im Dock ablegen ⌘M.
- **Gmail blocks `.dmg` attachments** (support.google.com/mail/answer/6590), also inside `.zip`/`.tgz` and password-protected archives. Personal Gmail send limit is 25 MB (answer/6584). Distribute the card as a **link** (Google Drive or the GitHub `latest` release), not as an attachment.

- **Older-Mac compatibility:** the DMG is **HFS+ + UDZO (zlib)**, which mounts on any macOS. Do **not** switch to APFS (needs macOS 10.13+) or `ULFO`/`ULMO` compression (10.11+ / 10.15+). The app binary is **universal (arm64 + x86_64)** with `-mmacosx-version-min=11.0` (matches `LSMinimumSystemVersion`). Without that flag clang stamps the build machine's OS (e.g. `minos 26.0`) and older Macs/Intel Macs may treat the app as incompatible, so the letter types never register. Check with `lipo -info` and `otool -l … | grep minos`.

### 3.8 Xmas Background & Layout Coupling
- `generate_xmas_bg.m` draws in **window points** (1 px = 1 pt, top-left origin) inside `WIN_W×WIN_H` = `1160×664`; tile positions live in `build_2027_dmg.m` (`cx = 730`, rows y = 120 / 388 / 476 / 564, step 78). **Change both together**: decorations are placed in the free wood between tile rows (gap band y≈180–340, bottom-right corner, under the tree).
- **Hint text on the table:** "Ziehe Buchstaben in ein leeres Finder-Fenster um selber Texte zu schreiben" in **Fira Sans Bold** 15 pt, dark brown, centered at x=726 with baseline y=618 (below the bottom keyboard row, right of the app label), drawn by `tableText()` in `generate_xmas_bg.m`. Like everything in the background it is 1x, so it is slightly soft on Retina.
- **Keep designed decorations above y ≈ 632:** a Finder path bar (per-user setting) covers the bottom ~28 pt of the window.
- **Users resize the window:** everything outside the designed `1160×664` area gets an even scatter of small presents, candy canes, Zimtsterne, baubles and sleds (`scatterOutsideWindow`, min spacing 210 pt, ~120 items) so enlarged windows never show empty wood.
- The background is **generated at build time** (`make dmg` → `build/xmas-bg.png`, deterministic `srand48(2026)`), not committed. The window background is 1x; decorations are slightly soft on Retina (a 2x multi-rep TIFF would fix that, at the cost of DMG size).
- Preview without Finder: render tiles with `ictool` and composite them over the background at the DMG positions (Finder icon positions are icon centers; at icon size 78 the visible keycap is ~63 pt).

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
│       ├── build_tiles.sh                    # actool + ictool + iconutil pipeline (still ships Assets.car)
│       └── build_2027_dmg.m
└── DocumentLetters/
    ├── Makefile
    ├── Info.plist
    ├── main.m
    ├── Resources/
    │   ├── AppIcon.icon/ (Shift key) + Tile[A-Z0-9].icon/ + TileDot.icon/ + TileExcl.icon/
    │   └── light-wood-bg.png                 # 3400x2200 uniform light wood (base for xmas-bg)
    └── scripts/
        ├── generate_tiles.m                  # Fira Code Bold keycap .icon generator (`--wood` also regenerates light wood)
        ├── generate_xmas_bg.m                # draws tree/presents/sled/candy canes on the wood -> build/xmas-bg.png
        ├── build_tiles.sh                    # ictool + 412x412@(50,50) pad_tile + iconutil + oxipng (no actool/Assets.car)
        ├── repack_icns.py                    # swaps oxipng-optimized PNG bytes back into iconutil's .icns
        └── build_2027_dmg.m                  # HAPPY 2027! + QWERTZ + vstl=icnv injection + bless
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
make            # `make all` (DocumentLetters also has an explicit `make icons`; TypeIconScrabble has no icon targets)

# Build and force-register the .app with LaunchServices
make register

# Create sample tile files in build/sample-tiles/ (with SetFile -a E hidden extensions)
make tiles

# Build the styled 2027 DMG
make dmg
```

### Icon Composer (`actool` & `ictool`) Commands
```sh
# Compile .icon bundles into macOS Assets.car (LiquidScrabble only — Document Letters no longer ships Assets.car)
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
"$LSREGISTER" -f "DocumentLetters/build/Xmas 2026.app"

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
hdiutil attach -readonly -noverify -noautoopen DocumentLetters/build/Xmas-2026.dmg

# Verify `vstl` ('icnv') record is present inside the mounted DMG's .DS_Store
xxd "/Volumes/Xmas 2026/.DS_Store" | grep -E "vstl|icnv|vSrn"

# Verify hidden extension flag on tile files
GetFileInfo "/Volumes/Xmas 2026/"*._D

# Detach
hdiutil detach "/Volumes/Xmas 2026"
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

## 6. Suggested Next Steps (Document Letters)

1. **Verify on a clean macOS machine:** Download `Xmas-2026.dmg` from the `latest` GitHub Release on a fresh Mac (app never registered) and check: auto-open on mount, Icon View (`vstl='icnv'`), `HAPPY 2027!`/QWERTZ layout positions over the tree/decorations, hidden extensions, and Shift `AppIcon` vs. `Tile*` size parity.
2. **Factor `.DS_Store` helper (later):** If more Document Letters DMG themes/layouts are added, extract `injectVstlIconView()` from `DocumentLetters/scripts/build_2027_dmg.m` into a reusable helper.
3. **Deprioritized:** Porting DMG reliability fixes to `LiquidScrabble` / `TypeIconScrabble` — only on explicit request.

---

## 7. Maintaining This File

- Keep `AGENTS.md` up to date in the **same commit** as any change that affects it: new/renamed targets or scripts, changed extensions or bundle IDs, DMG layout/size changes, newly discovered macOS gotchas, or completed "Next Steps" (remove or tick them off, and update the status note in §2).
- Prefer correcting stale facts over appending; verify commands/paths against the repo before documenting them.
