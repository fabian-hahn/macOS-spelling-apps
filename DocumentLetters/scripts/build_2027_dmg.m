#import <Cocoa/Cocoa.h>

static uint32_t readBE32(const uint8_t *p) {
    return ((uint32_t)p[0] << 24) | ((uint32_t)p[1] << 16) | ((uint32_t)p[2] << 8) | (uint32_t)p[3];
}
static void writeBE32(uint8_t *p, uint32_t v) {
    p[0] = (uint8_t)((v >> 24) & 0xFF);
    p[1] = (uint8_t)((v >> 16) & 0xFF);
    p[2] = (uint8_t)((v >>  8) & 0xFF);
    p[3] = (uint8_t)( v        & 0xFF);
}

/*
 * Ensures the Finder .DS_Store explicitly sets vstl = 'icnv' ("Always open in Icon View"),
 * so the DMG opens in Icon View even when the user's default Finder view is List or Column View.
 */
static BOOL injectVstlIconView(NSString *dsStorePath) {
    NSMutableData *data = [NSMutableData dataWithContentsOfFile:dsStorePath];
    if (!data || [data length] < 64) return NO;
    uint8_t *b = (uint8_t *)[data mutableBytes];
    NSUInteger len = [data length];

    if (memcmp(b + 4, "Bud1", 4) != 0) return NO;
    /* Already has vstl? */
    static const uint8_t vstlNeedle[10] = { 0,0,0,1, 0,0x2e, 'v','s','t','l' };
    for (NSUInteger i = 0; i + 10 <= len; i++) {
        if (memcmp(b + i, vstlNeedle, 10) == 0) return YES;
    }

    uint32_t rootOff = readBE32(b + 8);
    NSUInteger pos = (NSUInteger)rootOff + 4;
    if (pos + 8 > len) return NO;
    uint32_t nBlocks = readBE32(b + pos);
    pos += 8;
    NSUInteger addrsPos = pos;
    NSUInteger aligned = ((nBlocks + 255) / 256) * 256;
    pos += aligned * 4;
    if (pos + 4 > len) return NO;

    uint32_t nToc = readBE32(b + pos);
    pos += 4;
    NSUInteger dsdbOff = 0;
    for (uint32_t t = 0; t < nToc && pos < len; t++) {
        uint8_t tlen = b[pos++];
        if (pos + tlen + 4 > len) break;
        BOOL isDSDB = (tlen == 4 && memcmp(b + pos, "DSDB", 4) == 0);
        pos += tlen;
        uint32_t blk = readBE32(b + pos);
        pos += 4;
        if (isDSDB && blk < nBlocks) {
            uint32_t addr = readBE32(b + addrsPos + blk * 4);
            dsdbOff = (NSUInteger)(addr & ~0x1FU) + 4;
        }
    }
    if (dsdbOff == 0 || dsdbOff + 20 > len) return NO;

    /* Locate (".", "vSrn", "long", 4B) inside a leaf B-tree node (P == 0) */
    static const uint8_t vsrnNeedle[14] = { 0,0,0,1, 0,0x2e, 'v','S','r','n', 'l','o','n','g' };
    NSUInteger vsrnPos = NSNotFound;
    for (NSUInteger i = 0; i + 18 <= len; i++) {
        if (memcmp(b + i, vsrnNeedle, 14) == 0) { vsrnPos = i; break; }
    }
    if (vsrnPos == NSNotFound) return NO;

    /* Find the leaf block enclosing vsrnPos */
    NSUInteger leafOff = 0, leafSize = 0;
    for (uint32_t i = 0; i < nBlocks; i++) {
        uint32_t addr = readBE32(b + addrsPos + i * 4);
        if (addr == 0) continue;
        NSUInteger o = (NSUInteger)(addr & ~0x1FU) + 4;
        NSUInteger s = (NSUInteger)1U << (addr & 0x1FU);
        if (o <= vsrnPos && vsrnPos + 18 <= o + s && o + s <= len) {
            if (readBE32(b + o) == 0) { leafOff = o; leafSize = s; break; }
        }
    }
    if (leafOff == 0 || leafSize < 64) return NO;

    /* Verify at least 18 trailing zero bytes in the leaf block */
    for (NSUInteger i = leafOff + leafSize - 18; i < leafOff + leafSize; i++) {
        if (b[i] != 0) return NO;
    }

    NSUInteger insertAt = vsrnPos + 18;
    NSUInteger tailBytes = (leafOff + leafSize) - insertAt - 18;
    memmove(b + insertAt + 18, b + insertAt, tailBytes);
    static const uint8_t vstlRec[18] = {
        0,0,0,1, 0,0x2e, 'v','s','t','l', 't','y','p','e', 'i','c','n','v'
    };
    memcpy(b + insertAt, vstlRec, 18);

    /* Increment leaf record count and DSDB total record count */
    writeBE32(b + leafOff + 4, readBE32(b + leafOff + 4) + 1);
    writeBE32(b + dsdbOff + 8, readBE32(b + dsdbOff + 8) + 1);

    return [data writeToFile:dsStorePath atomically:YES];
}

/*
 * Builds Frohe-Weihnachten.dmg containing:
 *   - "HAPPY 2027!" dark-red keycap tiles across the top row
 *   - German QWERTZ keyboard rows along the bottom (Q..P, A..L, Y..M) = drag-out letter palette
 *   - "Xmas 2026.app" (Shift key icon) placed left next to Y on the bottom row
 *   - 3400x2200 snow-landscape background (.background/xmas.png, from generate_xmas_bg)
 *
 * Usage: build_2027_dmg <path/to/Xmas 2026.app> <path/to/xmas-bg.png> <out.dmg> <VolumeIcon.icns>
 */
/* HFS+ volume header (at partition start + 1024, and the alternate one 1024 bytes before the end of the volume):
 * finderInfo[2] (offset 0x58) = CNID of the folder Finder opens on mount; 2 = root. Works on a detached UDRW image,
 * whose file holds the raw disk sectors (GPT + HFS+ partition) uncompressed. */
static BOOL setOpenFolderInImage(NSString *imgPath) {
    FILE *f = fopen(imgPath.fileSystemRepresentation, "r+b");
    if (!f) return NO;
    uint8_t hdr[512];
    long part = -1;
    for (long off = 0; off < (4L << 20); off += 512) {
        if (fseek(f, off + 1024, SEEK_SET) != 0 || fread(hdr, 1, sizeof hdr, f) != sizeof hdr) break;
        if (hdr[0] == 'H' && (hdr[1] == '+' || hdr[1] == 'X') && hdr[2] == 0 && (hdr[3] == 4 || hdr[3] == 5)) { part = off; break; }
    }
    if (part < 0) { fclose(f); return NO; }
    long alt = part + (long)readBE32(hdr + 40) * (long)readBE32(hdr + 44) - 1024;
    uint8_t altSig[2] = {0};
    if (fseek(f, alt, SEEK_SET) != 0 || fread(altSig, 1, 2, f) != 2 || altSig[0] != 'H') { fclose(f); return NO; }
    uint8_t two[4];
    writeBE32(two, 2);
    BOOL ok = YES;
    long heads[2] = { part + 1024, alt };
    for (int i = 0; i < 2; i++)
        if (fseek(f, heads[i] + 0x58, SEEK_SET) != 0 || fwrite(two, 1, 4, f) != 4) ok = NO;
    if (fclose(f) != 0) ok = NO;
    return ok;
}

int main(int argc, const char *argv[]) {
    @autoreleasepool {
        if (argc < 5) {
            fprintf(stderr, "Usage: %s <Xmas 2026.app> <xmas-bg.png> <out.dmg> <VolumeIcon.icns>\n", argv[0]);
            return 1;
        }
        NSString *appSrc = [[NSString stringWithUTF8String:argv[1]] stringByStandardizingPath];
        NSString *woodSrc = [[NSString stringWithUTF8String:argv[2]] stringByStandardizingPath];
        NSString *finalDmg = [[NSString stringWithUTF8String:argv[3]] stringByStandardizingPath];
        NSString *volIconSrc = [[NSString stringWithUTF8String:argv[4]] stringByStandardizingPath];

        NSString *volName = @"Xmas 2026";
        NSString *mountDir = [NSString stringWithFormat:@"/Volumes/%@", volName];
        NSString *rwDmg = @"/tmp/xmas_2026_rw.dmg";
        NSFileManager *fm = [NSFileManager defaultManager];

        system("hdiutil detach \"/Volumes/Xmas 2026\" -force >/dev/null 2>&1 || true");
        [fm removeItemAtPath:rwDmg error:NULL];
        [fm removeItemAtPath:finalDmg error:NULL];

        /* 1. Create 250 MB HFS+ read-write DMG and mount it */
        int rc = system("hdiutil create -size 250m -fs HFS+ -volname \"Xmas 2026\" -ov /tmp/xmas_2026_rw.dmg >/dev/null");
        if (rc != 0) { fprintf(stderr, "hdiutil create failed\n"); return 1; }

        rc = system("hdiutil attach -readwrite -noverify -noautoopen /tmp/xmas_2026_rw.dmg >/dev/null");
        if (rc != 0 || ![fm fileExistsAtPath:mountDir]) { fprintf(stderr, "hdiutil attach failed\n"); return 1; }

        /* 2. Copy "Xmas 2026.app" and the Christmas background into the volume */
        NSString *appDst = [mountDir stringByAppendingPathComponent:@"Xmas 2026.app"];
        NSString *dittoCmd = [NSString stringWithFormat:@"ditto \"%@\" \"%@\"", appSrc, appDst];
        rc = system([dittoCmd UTF8String]);
        if (rc != 0) { fprintf(stderr, "ditto Xmas 2026.app failed\n"); return 1; }

        NSString *lsCmd = [NSString stringWithFormat:
            @"/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f \"%@\"", appDst];
        system([lsCmd UTF8String]);

        NSString *bgDir = [mountDir stringByAppendingPathComponent:@".background"];
        [fm createDirectoryAtPath:bgDir withIntermediateDirectories:YES attributes:nil error:NULL];
        NSString *bgDst = [bgDir stringByAppendingPathComponent:@"xmas.png"];
        [fm copyItemAtPath:woodSrc toPath:bgDst error:NULL];

        /* The volume icon is added later, in the -nobrowse remount (step 5): Finder deletes a
         * .VolumeIcon.icns copied in here while it applies the AppleScript styling (seen on macOS 26). */

        /* 3. Create the tile files (layout must match scripts/generate_xmas_bg.m, WIN_W x WIN_H):
         *    Top row:       H A P P Y   2 0 2 7 !   (half-step gap between words)
         *    (signature drawn into the background between the rows, next to the sled)
         *    Keyboard rows: Q W E R T Z U I O P Ü ẞ   (German QWERTZ incl. umlauts; ẞ next to Ü;
         *                   A S D F G H J K L Ö Ä      right end aligned with "!", overlaps the tree a bit)
         *                   [Shift App] Y X C V B N M , . -   (.komma_ .dot_ .enhyp_)
         */
        NSMutableArray *placements = [NSMutableArray array];
        const int W = 1160;
        const int H = 744;
        const int stepX = 72;          /* = Finder icon size (see AppleScript below) */
        const int cx = 730;            /* center of the HAPPY 2027! row */

        NSArray *msgExts = @[@"H_", @"A_", @"P_", @"P_", @"Y_", @"", @"2_", @"0_", @"2_", @"7_", @"!_"];
        int mx = cx - (9 * stepX + stepX / 2) / 2;   /* 9 full steps + 1 half step: 388..1072 */
        for (NSString *e in msgExts) {
            if ([e length] == 0) { mx += stepX / 2; continue; }
            [placements addObject:@[e, @(mx), @(130)]];
            mx += stepX;
        }
        /* No name tiles: the handwritten signature is part of the background
         * (generate_xmas_bg.m, right of the sled between HAPPY 2027! and the keyboard). */

        NSArray *row1 = @[@"Q_",@"W_",@"E_",@"R_",@"T_",@"Z_",@"U_",@"I_",@"O_",@"P_",@"UE_",@"SZ_"];
        int lastTopX = mx - stepX;                                    /* the "!" (1072) */
        int r1StartX = lastTopX - ((int)[row1 count] - 1) * stepX;    /* 280..1072 */
        for (NSUInteger c = 0; c < [row1 count]; c++) {
            [placements addObject:@[row1[c], @(r1StartX + (int)c * stepX), @(468)]];
        }

        NSArray *row2 = @[@"A_",@"S_",@"D_",@"F_",@"G_",@"H_",@"J_",@"K_",@"L_",@"OE_",@"AE_"];
        int r2StartX = r1StartX + (stepX / 2);
        for (NSUInteger c = 0; c < [row2 count]; c++) {
            [placements addObject:@[row2[c], @(r2StartX + (int)c * stepX), @(556)]];
        }

        NSArray *row3 = @[@"Y_",@"X_",@"C_",@"V_",@"B_",@"N_",@"M_",@"komma_",@"dot_",@"enhyp_"];
        int r3StartX = r1StartX + stepX; /* Shift key (the app) sits left of Y at r1StartX */
        for (NSUInteger c = 0; c < [row3 count]; c++) {
            [placements addObject:@[row3[c], @(r3StartX + (int)c * stepX), @(644)]];
        }
        NSString *appPos = [NSString stringWithFormat:@"{%d, 644}", r1StartX];

        NSMutableString *coordList = [NSMutableString stringWithString:@"{"];
        for (NSUInteger i = 0; i < [placements count]; i++) {
            NSArray *p = placements[i];
            NSString *ext = p[0];
            /* Unique invisible stem (1..N hair spaces) + hidden extension (.x_, .xx_, .komma_ ...) */
            NSMutableString *stem = [NSMutableString string];
            for (NSUInteger k = 0; k <= i; k++) [stem appendString:@"\u200A"];
            NSString *fname = [NSString stringWithFormat:@"%@.%@", stem, ext];
            NSString *fpath = [mountDir stringByAppendingPathComponent:fname];
            [@"" writeToFile:fpath atomically:YES encoding:NSUTF8StringEncoding error:NULL];
            [fm setAttributes:@{ NSFileExtensionHidden: @YES } ofItemAtPath:fpath error:NULL];

            if (i > 0) [coordList appendString:@", "];
            [coordList appendFormat:@"{%@, %@}", p[1], p[2]];
        }
        [coordList appendString:@"}"];

        /* Finder color labels per tile (same order as coords; 0 = none). With invisible names a label
         * shows as a small colored dot/glow under the icon.
         * 2 red, 1 orange, 3 yellow, 6 green, 4 blue, 5 purple, 7 gray.
         *   - HAPPY 2027! (the first 10 tiles): rainbow
         *   - F and J on the keyboard: gray, for the small tactile dents on F and J of a real German keyboard */
        const int rainbow[] = { 2, 1, 3, 6, 4, 5 };
        NSUInteger nMsg = 0;
        for (NSString *e in msgExts) if ([e length] > 0) nMsg++;
        NSMutableString *labelList = [NSMutableString stringWithString:@"{"];
        for (NSUInteger i = 0; i < [placements count]; i++) {
            NSArray *p = placements[i];
            int label = 0;
            if (i < nMsg) label = rainbow[i % 6];
            else if ([p[2] intValue] == 556 && ([p[0] isEqualToString:@"F_"] || [p[0] isEqualToString:@"J_"])) label = 7;
            [labelList appendFormat:@"%@%d", i > 0 ? @", " : @"", label];
        }
        [labelList appendString:@"}"];

        /* 4. Apply Finder .DS_Store layout using `tell disk volName` -> `container window`
         *    so it ALWAYS targets the DMG window regardless of other open Finder windows.
         */
        NSString *appleScript = [NSString stringWithFormat:
            @"set volAlias to POSIX file \"%@\" as alias\n"
            @"set bgAlias to POSIX file \"%@\" as alias\n"
            @"set coords to %@\n"
            @"set tileTags to %@\n"
            @"tell application \"Finder\"\n"
            @"  tell disk \"%@\"\n"
            @"    open\n"
            @"    delay 1.2\n"
            @"    set w to container window\n"
            @"    set current view of w to icon view\n"
            @"    set toolbar visible of w to false\n"
            @"    set statusbar visible of w to false\n"
            @"    set bounds of w to {160, 90, %d, %d}\n"
            @"    set opts to icon view options of w\n"
            @"    set arrangement of opts to not arranged\n"
            @"    set icon size of opts to 72\n"
            @"    set text size of opts to 10\n"
            @"    set shows item info of opts to false\n"
            @"    set background picture of opts to bgAlias\n"
            @"    delay 0.8\n"
            @"    set allNames to name of every item of volAlias\n"
            @"    repeat with nm in allNames\n"
            @"      set s to (nm as text)\n"
            @"      try\n"
            @"        if s starts with \"Xmas 2026\" then\n"
            @"          set position of item s of volAlias to %@\n"
            @"          set comment of item s of volAlias to \"Diese App hat 26 Datei-Endungen registriert. Damit bekommen die Dateitypen .x_ ihr Bild.\"\n"
            @"        else\n"
            @"          set idx to (offset of \".\" in s) - 1\n"
            @"          if idx ≥ 1 and idx ≤ (count of coords) then\n"
            @"            set position of item s of volAlias to item idx of coords\n"
            @"            if item idx of tileTags > 0 then set label index of item s of volAlias to item idx of tileTags\n"
            @"          end if\n"
            @"        end if\n"
            @"      end try\n"
            @"    end repeat\n"
            @"    update without registering applications\n"
            @"    delay 1.5\n"
            @"    close\n"
            @"    open\n"
            @"    delay 1.0\n"
            @"    close\n"
            @"  end tell\n"
            @"end tell\n",
            mountDir, bgDst, coordList, labelList, volName, 160 + W, 90 + H + 28, appPos];

        NSString *scptFile = @"/tmp/style_dl_2027_dmg.applescript";
        [appleScript writeToFile:scptFile atomically:YES encoding:NSUTF8StringEncoding error:NULL];
        rc = system("osascript /tmp/style_dl_2027_dmg.applescript");
        [fm removeItemAtPath:scptFile error:NULL];
        if (rc != 0) { fprintf(stderr, "osascript styling failed\n"); return 1; }

        /* 5. Detach so Finder finishes flushing .DS_Store, then remount -nobrowse to inject vstl='icnv' */
        sleep(1);
        system("sync");
        rc = system("hdiutil detach \"/Volumes/Xmas 2026\" >/dev/null");
        if (rc != 0) system("hdiutil detach \"/Volumes/Xmas 2026\" -force >/dev/null");

        rc = system("hdiutil attach -readwrite -noverify -noautoopen -nobrowse /tmp/xmas_2026_rw.dmg >/dev/null");
        if (rc == 0) {
            NSString *dsPath = [mountDir stringByAppendingPathComponent:@".DS_Store"];
            if (injectVstlIconView(dsPath)) {
                printf("Injected vstl=icnv into .DS_Store\n");
            } else {
                fprintf(stderr, "Warning: could not inject vstl=icnv into %s\n", [dsPath UTF8String]);
            }
            /* Volume icon (shown for the mounted disk on the Desktop / Finder sidebar): the "2027" keycap
             * (Fira Sans, deliberately different from the app's Shift key) as .VolumeIcon.icns + the "custom icon"
             * flag on the volume root. Done here, while Finder does not see the volume. */
            NSString *volIcon = [mountDir stringByAppendingPathComponent:@".VolumeIcon.icns"];
            if (![fm copyItemAtPath:volIconSrc toPath:volIcon error:NULL]) {
                fprintf(stderr, "cannot copy volume icon %s\n", volIconSrc.UTF8String); return 1;
            }
            system([[NSString stringWithFormat:@"SetFile -a C \"%@\"", mountDir] UTF8String]);
            system("sync");
            rc = system("hdiutil detach \"/Volumes/Xmas 2026\" >/dev/null");
            if (rc != 0) system("hdiutil detach \"/Volumes/Xmas 2026\" -force >/dev/null");
        }

        /* 6. Auto-open the window when the DMG is mounted: `bless --openfolder` is refused on Apple Silicon
         *    ("not supported"), so write the open-folder CNID (2 = volume root) into the HFS+ volume headers
         *    of the detached, uncompressed image directly. */
        if (setOpenFolderInImage(rwDmg)) printf("Set open-folder (auto-open window) in the volume header\n");
        else { fprintf(stderr, "could not set open-folder in %s\n", rwDmg.UTF8String); return 1; }

        NSString *convCmd = [NSString stringWithFormat:
            @"hdiutil convert \"%@\" -format UDZO -imagekey zlib-level=9 -o \"%@\" >/dev/null",
            rwDmg, finalDmg];
        rc = system([convCmd UTF8String]);
        [fm removeItemAtPath:rwDmg error:NULL];
        if (rc != 0) { fprintf(stderr, "hdiutil convert failed\n"); return 1; }

        printf("Created %s (HAPPY 2027! + QWERTZ keyboard + Shift app on Christmas wood)\n", [finalDmg UTF8String]);
    }
    return 0;
}
