# AGENTS.md — `macOS-spelling-apps`

Handoff & technical knowledge base for [`fabian-hahn/macOS-spelling-apps`](https://github.com/fabian-hahn/macOS-spelling-apps).
Captures every architectural decision, macOS Finder / Icon Composer / LaunchServices gotcha, and exact build/release command learned while building these apps and their custom-styled DMG disk images.

> **🎯 Current focus: `Document Letters` (`DocumentLetters/`).** It is the primary, actively developed app. `TypeIconScrabble` and `LiquidScrabble` are kept as reference/legacy: don't spend effort on them (e.g. porting DMG fixes) unless explicitly asked, but don't break their builds either.

---

## 1. Project Concept & Repository Rules

- **Goal:** Minimal macOS `.app` bundles that each register 36–37 custom document file extensions (`A–Z`, `0–9`, plus `.` in `Document Letters`) so empty files with hidden extensions act as draggable visual letter tiles in Finder and inside custom-styled DMG windows.
- **GitHub Repo:** `https://github.com/fabian-hahn/macOS-spelling-apps` (public, default branch `main`).
- **README Policy:** Do **not** auto-generate `README.md` unless explicitly asked — the owner plans to author `README.md` manually later.
- **Local-only files:** the root `.gitignore` keeps code-signing material (`*.cer`, `*.certSigningRequest`, `*.p12`, `*.p8`, `*.pem`, `*.key`, provisioning profiles) and `.vscode/` out of the public repo; `DocumentLetters/.gitignore` keeps `Resources/signature.png` out.
- **GitHub Releases Policy:** Always maintain **one rolling release** (`latest`) containing **strictly the 3 `.dmg` files** — delete all previous releases/tags before publishing so no old versions accumulate (`make release`).

---

## 2. The Three Apps & Current State (Document Letters = primary)

| App | Bundle Path | Bundle ID | Extensions | Icon Strategy | DMG Layout & Background |
|---|---|---|---|---|---|
| **Document Letters** (ships as **Xmas 2026**) | `DocumentLetters/build/Xmas 2026.app` | `com.effhaa.xmas2026` (UTIs: `com.effhaa.xmas2026.tile.*`) | `.A_`..`.Z_`, `.0_`..`.9_`, `.dot_` (period `.`), `.komma_` (comma `,`), `.!_` (exclamation), `.enhyp_` (en dash `–`, the keyboard's `-` key), `.AE_` `.OE_` `.UE_` (Ä Ö Ü), `.SZ_` (capital ẞ U+1E9E) — character first, so users with visible extensions see e.g. `.H_`. The **old `._x` forms** (`._A`…, `._-`, `._!`) **stay registered** on the same UTIs for recipients of the first card version. | **Opaque red keycaps** (since 2026-12-20; translucent "candy" glass 2026-12-19/20, see §3.3) (44 `Tile*.icon` + Shift-key `AppIcon.icon` + `VolumeIcon.icon`, owner: "like a red hard candy"): bright red gradient icon fill + full-bleed non-glass `KeycapShade.svg` (polished sheen, dish, lower lip) + white **Fira Sans Bold** glyph as a Liquid Glass layer (owner switched Fira Code → Fira Sans → Fira Code → **Fira Sans** on 2026-12-19; Fira Sans has ẞ too). Single edge (no own rounded rect/stroke → the icon mask is the only outline). The see-through candy body (`scripts/candy_tile.m`, §3.3) is switched off (`OPAQUE_ICONS=1` in `build_tiles.sh`). All `.icns` padded to the `412×412 @ (50,50)` grid. **No `Assets.car`** — `.icns` only (max 256 px), see §3.6. | `1160×744` window on `build/xmas-bg.png` (3400×2200 **snow landscape** drawn entirely by `generate_xmas_bg.m`: night-blue sky with moon, distant mountains, hills with small firs, snowfield, falling snow): large Christmas tree on the left (~1/3 cut off), German-style presents under it, sled + candy canes + Zimtsterne scattered. Top row `HAPPY 2027!` (half-step word gap), the owner's **handwritten signature** (`Resources/signature.png`, drawn into the background where the former `FABIAN` tiles were: x 676–1036, top y 212, right of the sled; it replaced the name tiles because recipients read `FABIAN` as the addressee), German **QWERTZ** keyboard incl. umlauts (`Q..P Ü ẞ`, `A..L Ö Ä`, `[Shift App] Y..M , . –`; ẞ next to Ü per owner), right end aligned with the `!` (x 280–1072), overlapping the tree a little (owner OK). Finder icon size and step **72** (was 78). `!` is not on the keyboard. |
| **TypeIconScrabble** | `TypeIconScrabble/build/TypeIconScrabble.app` | `de.iconviewer.typeiconscrabble` | `.A-`..`.Z-`, `.0-`..`.9-` | **Zero pixel assets.** Documents use `UTTypeIconText` + `UTTypeSymbolName` + `ISDocumentIconConfiguration.ISSymbolName` (36 distinct SF Symbols). App icon uses `CFBundleIcons.ISGraphicIconConfiguration.ISSymbolName = "puzzlepiece.fill"` (no background/text → macOS renders default System Blue Liquid Glass squircle). | Plain Finder window (`920×540`), `2 0 2 7` top-center, 3 rows `A–Z` bottom, app bottom-left. |
| **LiquidScrabble** | `LiquidScrabble/build/LiquidScrabble.app` | `de.iconviewer.liquidscrabble` | `.-A`..`.-Z`, `.-0`..`.-9` | **Multi-layer Liquid Glass `.icon` bundles** (`AppIcon.icon` + 36 `Tile*.icon`): wood tile + rounded glass layer + CoreText-outlined SF Pro Bold SVG glyph. Compiled via `actool` into `Assets.car` + rendered via `ictool` to `.icns`. | Uniform seamless dark walnut wood (`wood-table-bg.png`), `860×540`, app top-left, `2 0 2 7` top-center, 3 rows `A–Z` bottom. |

> **Important status difference across the 3 DMG builders:**
> `DocumentLetters/scripts/build_2027_dmg.m` has all the **latest Finder/DMG reliability fixes** (`tell disk volName` → `container window`, binary `.DS_Store` `vstl='icnv'` injection via `-nobrowse` remount, and the open-folder field written into the HFS+ volume header (`bless --openfolder` does not work on Apple Silicon)).
> `LiquidScrabble/scripts/build_2027_dmg.m` and `TypeIconScrabble/scripts/build_2027_dmg.m` still use the older `open volAlias / front Finder window` pattern and do **not** yet have `vstl='icnv'` injection or `bless --openfolder`. Porting is **deprioritized** while the focus is Document Letters.

---

## 3. Design Decisions & Technical Lessons Learned

### 3.1 File Extension Naming & Collisions
- **macOS extensions are case-insensitive** in LaunchServices (`CFBundleTypeExtensions` / `UTTypeTagSpecification`).
- Common short extensions like `.aa`–`.zz` and `.aaa`–`.zzz` **collide with existing system or third-party UTIs** (e.g., `.aa` is already registered).
- **Decision:** Use punctuation-delimited extensions that don't collide:
  - `TypeIconScrabble`: `.A-`..`.Z-`, `.0-`..`.9-`
  - `LiquidScrabble`: `.-A`..`.-Z`, `.-0`..`.-9`
  - `Document Letters`: `.A_`..`.Z_`, `.0_`..`.9_`, `.dot_` (period), `.komma_` (comma), `.!_` (exclamation), `.enhyp_` (en dash `–`, shown on the `-` key; owner-chosen names), `.AE_` `.OE_` `.UE_` `.SZ_` (Ä Ö Ü ẞ — 3-character extensions; `.-_` and `.~_` existed only in unreleased builds and were dropped). Checked collision-free with `UTType(filenameExtension:)` (all return `dyn.*`). Info.plist lists each letter extension in upper **and** lower case.

### 3.2 Invisible Filenames & Hiding Extensions
- macOS has **no per-folder "hide extensions" setting** — hiding extensions is controlled by:
  1. Per-file flag `NSFileExtensionHidden = @YES` (or `SetFile -a E <file>`), **and**
  2. The global user Finder preference *"Show all filename extensions"* (which overrides per-file hiding if enabled by the user).
- To give every tile in the same folder a unique, invisible display name:
  - Each file's stem is `1..N` Unicode **Hair Space** characters (`\u200A`), followed by `.ext` (e.g. `"\u200A\u200A\u200A.S_"`).
  - The number of hair spaces before the dot is the 1-based tile index: Document Letters uses `idx = (offset of "." in s) - 1` in AppleScript (works for 2- and 3-character extensions like `.SZ_`), letting the styling script map each file unambiguously to its `{x, y}` coordinate.
  - *(LiquidScrabble/TypeIconScrabble still use `idx = (length of s) - 3`, which assumes every extension has exactly 2 characters.)*

### 3.3 Icon Composer (`.icon`) & Liquid Glass Behavior
- **No native text layers exist** in Liquid Glass / Icon Composer `.icon` bundles — all letters are compiled as vector `<path>` SVGs.
  - `DocumentLetters/scripts/generate_tiles.m` uses `CoreText` (`CTFontCreatePathForGlyph` on `FiraSans-Bold`, falling back to SF Pro Bold with a warning if the font is not installed) to outline each character into `1024×1024` SVG paths (Y-flip `1024.0 - y`). Horizontal centering uses the glyph bbox; vertical placement centers the font's **cap height**, so `.` sits on the baseline and `!` spans cap height (the en dash sits at its natural math-axis height). Fira Code/Fira Sans are SIL OFL, so embedding outlines is fine. The hint text and the `2027` volume icon use Fira Sans Bold.
  - **Avoid double edges:** any layer that draws its own rounded rect/rim inside the icon creates a second outline next to the icon mask. Keep body shading full-bleed and let the icon `fill` + mask define the single edge.
  - LiquidScrabble/TypeIconScrabble still use SF Pro Bold.
- **App Icon vs. Document Icon Sizing Mismatch (Critical!):**
  - On macOS, `.app` icons are automatically inset by macOS into a `412×412 @ (50, 50)` grid inside `512×512` with an OS drop shadow, whereas custom document `.icns` files render full-bleed (`512×512`).
  - Left unadjusted, the `.app` icon looks ~20% smaller than adjacent document tiles!
  - **Fix (`DocumentLetters/scripts/build_tiles.sh`):** Run the inline `pad_tile` helper on `AppIcon` **and** all 44 tiles (since Assets.car was dropped, the app icon comes from `AppIcon.icns` and needs the same framing) to draw each `512×512` `ictool` render into `NSMakeRect(50.0, 50.0, 412.0, 412.0)` inside `512×512` with matching drop shadow (dark red `alpha 0.22` like a candy's tinted shadow, offset `(0, -4)`, blur `7.0`).
- **All icons are opaque again (owner decision 2026-12-20):** macOS 26 puts a **translucent app icon** into the grey "legacy" squircle frame (the Shift key showed small on a light square). Verified: the icon file was byte-identical in builds 13/14, and both got the frame on macOS 26, while the same icon rendered opaque gets none; Mojave never frames icons. The owner then chose opaque for **all** icons for a uniform look. `build_tiles.sh`: `OPAQUE_ICONS=1` (default) uses ictool's opaque render; `OPAQUE_ICONS=0 make icons` brings the candy glass back for tiles; the app icon is always opaque. The email preview image (`build/xmas-2026-card-email.jpg`) was intentionally left with the candy look.
- **Translucent "candy" keycaps (`scripts/candy_tile.m`, currently OFF):** `ictool` always renders `.icon` bundles **fully opaque** (alpha in the `fill` color, a glass body layer and the `ClearLight`/`ClearDark` renditions were all tried: no real transparency). So `build_tiles.sh` renders every icon twice — complete, and a temp copy without its `Glyph` group — and `candy_tile` builds a glass look from the difference: body alpha ≈ 0.85 in the middle (owner pick after trying 0.45 and 0.65) rising to 0.93 at a slightly deeper-red rim that starts late (r ≈ 0.88, args `[alpha] [rimStart]`; an earlier r ≈ 0.66 rim looked too thick on a normal desktop), a warm caustic glow in the lower half, a thin bright inner edge on the upper half, the render's specular sheen kept opaque; the white glyph stays opaque. Tried 0.80/0.60/0.45/0.30 (owner wanted "transparent, glass-like", 0.80 read as solid). Over the light snow a see-through red necessarily turns rosy (Finder composites "over", not multiply like real tinted glass).
  - **Transparent App Icon doesn't work well:** Attempting an almost-invisible transparent app icon looked awkward in Finder; replacing it with a matching red glass **Shift key** icon placed left of `Y` on the QWERTZ keyboard worked much better.
- **Pixel-less System Icons (`TypeIconScrabble`):**
  - `UTTypeIconText` alone produced weak/inconsistent document icons; adding `UTTypeSymbolName` + `ISDocumentIconConfiguration.ISSymbolName` + `UTTypeIconText` produces crisp vector document icons.
  - In Finder Icon View on macOS 26, the SF Symbol starts rendering cleanly above ~70% icon zoom.
  - `CFBundleIcons` → `ISGraphicIconConfiguration` → `ISSymbolName` (without background color or text) causes macOS 26 to render a default System Blue Liquid Glass app squircle.
- **macOS Icon Cache Caveat:**
  - Rebuilding an app with resized icons on the same Mac can leave individual tiles (e.g., `M` or `Shift`) stuck at stale sizes due to aggressive LaunchServices / IconServices caching. Always test final DMGs on a clean Mac or after flushing icon caches (commands below).

### 3.4 Finder DMG Background Images
- **Finder does not tile/repeat** the DMG window background (per owner): if the window is resized larger than the image, the area beyond it is empty. The background must therefore be **at least as large as a large monitor** — do **not** shrink it to save DMG size.
- **Decision:** Generate a large (`3400×2200`) completely **uniform** wood grain texture (`light-wood-bg.png` / `wood-table-bg.png`) and store it inside the DMG at `.background/wood.png`. Any themed background (e.g. the Xmas snow landscape) must keep this size.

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
   - The classic fix `bless --folder <vol> --openfolder <vol>` is **refused on Apple Silicon** ("The 'openfolder' is not supported on Apple Silicon devices", also under Rosetta). The builder had hidden that error with `>/dev/null`, so every DMG built on this Mac until 2026-12-20 (incl. notarized builds 13 and 14) did **not** auto-open (`bless --info <vol>` → `finderinfo[2]: 0`).
   - **Fix (`setOpenFolderInImage()`):** after the final detach, write the open-folder CNID `2` (volume root) into `finderInfo[2]` (offset `0x58`) of the HFS+ **primary and alternate** volume headers directly in the uncompressed UDRW image file (raw sectors: GPT, partition at 20480), then `hdiutil convert -format UDZO`. Verified: `bless --info` shows the root, `fsck_hfs -n` clean, and `open <dmg>` opens the styled window by itself (control image without the field: no window).
4. **Finder Color Tags (`label index`)** (used on the former `DASBURO` banner, removed for the Xmas card):
   - AppleScript `set label index of item s of volAlias to <N>` writes classic Finder tag dots:
     `2` = Red, `1` = Orange, `3` = Yellow, `6` = Green, `4` = Blue, `5` = Purple, `7` = Gray.
5. **RW DMG temp image size:**
   - Must have enough free space for `.app` + 40 `.icns` + background PNG + `.DS_Store`: `250m` (`DocumentLetters`), `120m` (`LiquidScrabble`), `20m` (`TypeIconScrabble`). Final `UDZO` (`zlib-level=9`) compresses tightly.
6. **Note on Finder "Snap to Grid":**
   - Setting `arrangement of opts to snap to grid` fights custom staggered keyboard/banner pixel coordinates; always use `set arrangement of opts to not arranged` for custom DMG layouts.

### 3.6 App Size: `.icns`-only Icons (Document Letters)
- The DMG was 24–25 MB; ~19 MB of that was the 37 tile `.icns` (each stored the 512 px PNG **twice**: `512x512` and `256x256@2x`), plus a 2 MB `AppIcon.icns` (1024 px, also duplicated) and a 1.9 MB `Assets.car` (only the Liquid Glass app icon — tiles were never in it).
- **Decisions (owner):** icon images are capped at **256 px** (tiles show at 72 pt = 144 px Retina in the DMG); the background stays full-size (§3.4).
- **Now:** every `.icns` tops out at `icon_256x256` / `icon_128x128@2x` (256 px), PNGs are losslessly recompressed with `oxipng --opt max --strip safe` (~-33%), and `Assets.car` + `CFBundleIconName` are removed so all macOS versions read `CFBundleIconFile` = `AppIcon.icns`. Result: app 23 MB → 3.3 MB, DMG 25.1 MB → **4.0 MB** (9.3 MB at the earlier 512 px cap). With the translucent candy keycaps (alpha gradients compress worse) and 44 tiles the DMG is **5.1 MB** (2026-12-19).
- **Gotcha:** `iconutil` decodes and re-encodes PNGs, discarding `oxipng` gains → `scripts/repack_icns.py` puts the optimized PNG bytes back into the `.icns` after `iconutil`. `oxipng` is optional (`brew install oxipng`); without it the build still works, just larger.
- **Verified on macOS 26.5:** without `Assets.car`, the padded `AppIcon.icns` renders at the same size as the tiles and is **not** put into the grey Tahoe "legacy icon" squircle. Pre-Liquid-Glass macOS uses `CFBundleIconFile` natively; still verify on a clean Mac (§6).
- **If the Shift icon looks smaller than the tiles** after a rebuild: measured files are identical (206×206 opaque @ 25 px margin on a 256 canvas, also via `NSWorkspace iconForFile`), so it is a **stale IconServices cache** — flush it (§5) and reopen the DMG; confirmed fixed by owner on 2026-12-18.
- **Quick stale-cache test:** if Finder's icon view shows old tile artwork but **Get Info (⌘I)** on the same file shows the new icon, the build is correct and only Finder's cache is stale. Clearing `~/Library/Caches/com.apple.iconservices.store` alone is not enough (Finder kept old tiles; it can also hang briefly while icons rebuild); also clear the system store `/Library/Caches/com.apple.iconservices.store` (sudo) and restart `iconservicesd`/`iconservicesagent`, or simply reboot. New extensions (e.g. `.!_`) and the app icon refresh immediately; recipients' Macs are unaffected.

### 3.7 Naming & Distribution (Xmas 2026 card)
- Source folder and scripts keep the `DocumentLetters` name; the **shipped** product is renamed: app `Xmas 2026.app` (executable `Xmas2026`, `CFBundleName`/`DisplayName` = `Xmas 2026`, bundle ID `com.effhaa.xmas2026`, UTIs `com.effhaa.xmas2026.tile.*`, kind strings `Xmas 2026 Letter A`…), DMG volume `Xmas 2026`, file `DocumentLetters/build/Frohe-Weihnachten.dmg` (renamed from `Xmas-2026.dmg` on 2026-12-20, owner request; only the file name changed, so the notarization stayed valid: the ticket is bound to the contents). File extensions are `.A_`… (changed from `._A` on 2026-12-18). The old `_x` extensions are **kept as extra tags on the same UTIs/document types** (owner decision), so tiles from the first card version keep their icons; `CFBundleVersion` was bumped (now 16) so LaunchServices prefers the new app. When editing Info.plist, keep both forms (new `x_` first).
- The DMG builder places the app via AppleScript `if s starts with "Xmas 2026"` — keep it in sync with the app name.
- After renaming, unregister stale LaunchServices entries (`lsregister -u <old path>` incl. `/Volumes/<old volume>/<old app>`, then `lsregister -gc`) so two type IDs don't claim the same extensions.
- **Color labels:** the AppleScript sets Finder `label index` on the 10 HAPPY 2027! tiles (`rainbow` list: red, orange, yellow, green, blue, purple, repeating). With hair-space names the label shows as a small colored dot/glow under each icon (owner request); on the keyboard only **F** and **J** get a **gray** label (they stand for the small tactile dents on F and J of a real German keyboard, owner request); all other keys stay unlabeled. The per-tile `tileTags` list is built in ObjC next to `coords` (do **not** name an AppleScript variable `labels`: it is a Finder dictionary term, and the error is swallowed by the `try`). Labels live in the volume's `.DS_Store`/xattrs and are not copied meaningfully when recipients drag a tile out.
- **Get Info comment on the app:** the DMG builder's AppleScript sets the Finder comment of `Xmas 2026.app` (stored in the volume's `.DS_Store`): "Diese App hat 26 Datei-Endungen registriert. Damit bekommen die Dateitypen .x_ ihr Bild." — owner wording: "26" on purpose (simpler to understand than the real 39 + legacy forms); mention only the new `.x_` form.
- **Why a read-only DMG (key mechanic):** the compressed `UDZO` image mounts **read-only**, so Finder can only **copy** a tile out of it: every drag duplicates the letter and the palette never empties. A writable folder (or a ZIP extracted on Windows, tested by the owner 2026-12-18) **moves** the file on drag, so letters disappear after one use. Windows is not pursued for now; it also has no per-folder background or free icon layout.
- **Bottom keyboard = drag-out letter palette, kept as-is (owner decision 2026-12-18):** recipients drag single tiles into their own Finder window. Repeated letters trigger Finder's "Replace / Keep both" dialog and copies keep visible names/extensions — accepted: recipients rename files themselves, and most users have filename extensions visible anyway. No duplicate tiles in the palette, no "message maker" app feature.
- **App window (`main.m`):** only one button, "Ordner mit allen Buchstaben öffnen" (Return), which creates `~/Desktop/Xmas2026-Tiles` with all 44 tiles (`A–Z`, `0–9`, `.`, `,`, `!`, `–`, `Ä Ö Ü ẞ`; visible `01`…`44` stems, hidden extensions). German app menu: Über Xmas 2026 (About panel text from `NSHumanReadableCopyright`), Ausblenden ⌘H, Beenden ⌘Q; Fenster menu: Schließen ⌘W, Im Dock ablegen ⌘M.
- **Volume icon:** `build_2027_dmg.m` copies `build/work/VolumeIcon.icns` (a red keycap with **"2027" in Fira Sans Bold**, generated as `Resources/VolumeIcon.icon` by `generate_tiles.m`, rendered by `build_tiles.sh` into `build/work/`, **not** into the app bundle) to `.VolumeIcon.icns` and sets the custom-icon flag on the volume root (`SetFile -a C`). **Gotcha:** Finder (macOS 26) **deletes** a `.VolumeIcon.icns` that is on the volume while the AppleScript styling runs (found 2026-12-20: every earlier DMG shipped without it), so the builder copies it during the `-nobrowse` remount (step 5), after styling. It deliberately differs from the app's Shift-key icon so the mounted disk is not confused with the app. The `.dmg` **file's** own icon cannot be customized reliably (a custom file icon lives in a resource fork / xattr that downloads strip).
- **Gmail blocks `.dmg` attachments** (support.google.com/mail/answer/6590), also inside `.zip`/`.tgz` and password-protected archives. Personal Gmail send limit is 25 MB (answer/6584). Distribute the card as a **link** (Google Drive or the GitHub `latest` release), not as an attachment.

- **Signing & notarization (since 2026-12-19):** `make dmg` auto-detects the `Developer ID Application: Fabian Hahn (82RC6WWDNA)` certificate (login keychain), signs the app with hardened runtime and signs the DMG. **Notarization is a separate step** (owner decision: no upload to Apple for every test build): `make notarize` (in `DocumentLetters/` or top level) uploads the DMG to Apple's notary service with the `notarytool` keychain profile **`xmas2026`** (Apple ID + app-specific password, stored by the owner), staples the ticket and checks with `spctl` (`source=Notarized Developer ID`), ~2–5 min. Each rebuild needs a new upload (the ticket is bound to the file hash). `make release` = `dmg` + `notarize` + `publish-release`; `publish-release` refuses to publish an un-stapled `Frohe-Weihnachten.dmg` (`stapler validate`). **Gotcha:** a freshly downloaded Developer ID cert shows as "0 valid identities" until Apple's **Developer ID G2** intermediate (`apple.com/certificateauthority/DeveloperIDG2CA.cer`) is imported into the login keychain; macOS only ships the old G1 one. Cert valid until 2028-01-18. Without the cert/profile the build still works, it's just unsigned or not notarized (the Makefile prints a warning).
- **Older-Mac compatibility:** the DMG is **HFS+ + UDZO (zlib)**, which mounts on any macOS. Do **not** switch to APFS (needs macOS 10.13+) or `ULFO`/`ULMO` compression (10.11+ / 10.15+). The app binary is **universal (arm64 + x86_64)** with `-mmacosx-version-min=10.13` (matches `LSMinimumSystemVersion` 10.13; the arm64 slice is automatically 11.0). Lowered from 11.0 on 2026-12-20 after the owner's test on an Intel Mac with **macOS 10.14.6 Mojave** refused to open the app ("erfordert macOS 11.0 oder neuer"); the DMG window, background and keycap icons already worked there. The only macOS 11 API was `NSControlSizeLarge` (now behind `@available`). Check new APIs with `-Wunguarded-availability-new`. 10.13 is the lowest target current Xcode supports. Without the flag clang stamps the build machine's OS (e.g. `minos 26.0`) and older Macs may treat the app as incompatible. Check with `lipo -info` and `otool -l -arch x86_64 … | grep -A4 LC_VERSION_MIN` (x86_64 shows `version 10.13`) / `grep minos` (arm64).
- **Old-macOS DMG check (2026-12-20, after a recipient's Mojave Mac froze and then showed the question-mark folder at boot, with the app refused because build 13 needed macOS 11, i.e. none of its code ran):** both notarized DMGs pass `hdiutil verify`, `fsck_hfs -n -f` (HFS+, GPT, UDZO), a strict `.DS_Store` B-tree parse (50 records, sorted, counts match, `icvp` has the old `backgroundImageAlias` that Mojave reads, plus `pBBk`), and a structural check of all 91 `.icns` (TOC sizes, PNG CRCs, all 8-bit RGBA). Known public reports: a library-written `.DS_Store` crashing Finder on 10.12–10.14 (Bitcoin Core #14414) and backgrounds not showing on old macOS (Apple forums 836253, answer: HFS+, copy the image first); neither matches. Assessment: failing startup disk on her side; the card was at most the last disk activity.
- **Archived notarized builds:** `DocumentLetters/notarized/` (local, `*.dmg` is gitignored) keeps earlier notarized release DMGs, `Frohe-Weihnachten-build13-notarized.dmg` (macOS 11+ version, published 2026-12-19/20) `Frohe-Weihnachten-build14-notarized.dmg` (macOS 10.13+, published 2026-12-20, notarization id d21baef5) and `Frohe-Weihnachten-build16-notarized.dmg` (opaque icons, auto-open + volume icon fixed, published 2026-12-21, notarization id 8bd1c626), because `make dmg` overwrites `build/Frohe-Weihnachten.dmg` (owner request: keep the originally signed DMG).

### 3.8 Xmas Background & Layout Coupling
- `generate_xmas_bg.m` draws in **window points** (1 px = 1 pt, top-left origin) inside `WIN_W×WIN_H` = `1160×744`; tile positions live in `build_2027_dmg.m` (`cx = 730` = center of HAPPY 2027! (x 388–1072), rows y = 130 (HAPPY 2027!) / 468 (x 280–1072) / 556 (x 316–1036) / 644 (Shift app at 280, Y..M , . – 352–1000), step 72; window bounds top-left 160,90). **Change both together**: decorations are placed in the free snow between tile rows (the signature box `SIG_X/SIG_Y/SIG_W` = x 676–1036, y ≈212–420, drawn last so falling snow never covers it; Zimtsterne sit in the gaps of its upper edge; the sled sits left of it at x≈420–600; bottom-right corner: present moved to (1040, 712) right of/below the `–` key; under the tree — presents kept left of x≈245 so the Shift app key and its `Xmas 2026` label stay clear). The tree is drawn in its original 664-high coordinates and scaled 1.12× around its trunk base, moved to (70, 695).
- **Signature:** `Resources/signature.png` is the owner's scanned signature turned into black ink + alpha (paper removed, specks < 400 px dropped, cropped, 900 px wide). `generate_xmas_bg <out.png> [signature.png]` clip-masks it in near-black dark gray ink (`rgba(0.12, 0.12, 0.13, 0.95)`; navy and a brighter blue were tried), rotated `SIG_ROT` = 9° clockwise so the rising handwriting runs level (`drawSignature()`); without the argument the card has no name. **Not in git** (owner decision: the repo is public): `DocumentLetters/.gitignore` excludes it; keep the file locally (the owner has the original scans). The Makefile passes it only if it exists (`$(wildcard ...)`), so a fresh clone builds a card without a name.
- **Hint text in the snow:** "Ziehe Buchstaben auf den Desktop um selber Texte zu schreiben" in **Fira Sans Bold** 15 pt, dark navy, centered at x=676 (keyboard center) with baseline y=698 (below the bottom keyboard row, right of the app label), drawn by `tableText()` in `generate_xmas_bg.m` (falling snow skips its box). Like everything in the background it is 1x, so it is slightly soft on Retina.
- **Flying Santa:** `flyingSanta(940, 50)` draws Santa in a red sleigh with three reindeer (lead one with a red nose), nose-up (−0.20 rad, scale 0.75) towards the upper right, with a sparkle trail that swoops down where three small presents (`tinyPresent`) were dropped. It must stay in the sky strip **above the HAPPY row (y < ~92)** and inside x < 1160.
- **Easter egg (hidden):** `easterEgg(EGG_X, EGG_Y)` draws a painted pastel Easter egg in a straw nest at (1700, 1000), far outside the designed window, found only by enlarging the window a lot. `scatterOutsideWindow` keeps a 170 pt radius around it free.
- **Keep designed decorations above y ≈ 712:** a Finder path bar (per-user setting) covers the bottom ~28 pt of the window.
- **Users resize the window:** everything outside the designed `1160×744` area gets an even scatter of small presents, candy canes, Zimtsterne, baubles and sleds (`scatterOutsideWindow`, min spacing 210 pt, ~120 items) so enlarged windows never show empty snow; scatter only lands below the snow horizon (`groundY(x) + 50`), never in the sky. The landscape layers (`mountainY`/`hillY`/`groundY`) span the full 3400 width.
- The background is **generated at build time** (`make dmg` → `build/xmas-bg.png`, deterministic seeds: landscape `1225`, decorations `2026`, snowfall `2412`), not committed. `light-wood-bg.png` is no longer used by the Xmas card. The window background is 1x; decorations are slightly soft on Retina (a 2x multi-rep TIFF would fix that, at the cost of DMG size).
- Preview without Finder: render tiles with `ictool` and composite them over the background at the DMG positions (Finder icon positions are icon centers; at icon size 72 the visible keycap is ~58 pt).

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
    │   ├── AppIcon.icon/ (Shift key) + Tile[A-Z0-9].icon/ + TileDot/Comma/Excl/Dash/AE/OE/UE/SZ.icon/ + VolumeIcon.icon/ ("2027", DMG only)
    │   ├── signature.png                     # handwritten signature (ink as alpha), drawn into the background — local only, gitignored
    │   └── light-wood-bg.png                 # 3400x2200 uniform light wood (legacy; Xmas bg no longer uses it)
    └── scripts/
        ├── generate_tiles.m                  # Fira Sans Bold keycap .icon generator (`--wood` also regenerates light wood)
        ├── generate_xmas_bg.m                # snow landscape + tree/presents/sled/candy canes -> build/xmas-bg.png
        ├── build_tiles.sh                    # ictool (x2) + candy_tile + 412x412@(50,50) pad_tile + iconutil + oxipng (no actool/Assets.car)
        ├── candy_tile.m                      # makes keycap bodies translucent (full vs. glyph-less render)
        ├── repack_icns.py                    # swaps oxipng-optimized PNG bytes back into iconutil's .icns
        └── build_2027_dmg.m                  # HAPPY 2027! + QWERTZ + vstl=icnv injection + open-folder in HFS+ header
```

---

## 5. Exact Commands Reference

### Top-Level Workflow (run from `/Users/fh/macOS-spelling-apps`)
```sh
# Build & register all 3 apps with LaunchServices
make

# Build all 3 styled 2027 DMGs
make dmg

# Build all 3 DMGs, notarize Xmas 2026 and overwrite the single rolling GitHub Release (`latest`)
make release

# Upload the Xmas 2026 DMG to Apple's notary service + staple (extra step, only for builds that leave the Mac)
make notarize

# Publish existing built DMGs without rebuilding (deletes all old releases/tags first; requires a notarized Frohe-Weihnachten.dmg)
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
hdiutil attach -readonly -noverify -noautoopen DocumentLetters/build/Frohe-Weihnachten.dmg

# Verify `vstl` ('icnv') record is present inside the mounted DMG's .DS_Store
xxd "/Volumes/Xmas 2026/.DS_Store" | grep -E "vstl|icnv|vSrn"

# Verify hidden extension flag on tile files
GetFileInfo "/Volumes/Xmas 2026/"*.D_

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

1. **Verify on a clean macOS machine:** Download `Frohe-Weihnachten.dmg` from the `latest` GitHub Release on a fresh Mac (app never registered) and check: auto-open on mount, Icon View (`vstl='icnv'`), `HAPPY 2027!`/QWERTZ layout positions over the tree/decorations, hidden extensions, and Shift `AppIcon` vs. `Tile*` size parity.
2. **Factor `.DS_Store` helper (later):** If more Document Letters DMG themes/layouts are added, extract `injectVstlIconView()` from `DocumentLetters/scripts/build_2027_dmg.m` into a reusable helper.
3. **Deprioritized:** Porting DMG reliability fixes to `LiquidScrabble` / `TypeIconScrabble` — only on explicit request.

---

## 7. Maintaining This File

- Keep `AGENTS.md` up to date in the **same commit** as any change that affects it: new/renamed targets or scripts, changed extensions or bundle IDs, DMG layout/size changes, newly discovered macOS gotchas, or completed "Next Steps" (remove or tick them off, and update the status note in §2).
- Prefer correcting stale facts over appending; verify commands/paths against the repo before documenting them.
