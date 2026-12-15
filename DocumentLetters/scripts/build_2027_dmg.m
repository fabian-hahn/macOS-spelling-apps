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
 * Builds DocumentLetters-2027.dmg containing:
 *   - "DASBURO.COM" shiny red glass tiles centered across the top row
 *   - "2 0 2 7" shiny red glass tiles centered underneath
 *   - German QWERTZ keyboard rows along the bottom (Q..P, A..L, Y..M)
 *   - "Document Letters.app" (Shift key icon) placed left next to Y on the bottom row
 *   - Huge uniform light wood background (.background/wood.png)
 *
 * Usage: build_2027_dmg <path/to/Document Letters.app> <path/to/light-wood-bg.png> <out.dmg>
 */
int main(int argc, const char *argv[]) {
    @autoreleasepool {
        if (argc < 4) {
            fprintf(stderr, "Usage: %s <Document Letters.app> <light-wood-bg.png> <out.dmg>\n", argv[0]);
            return 1;
        }
        NSString *appSrc = [[NSString stringWithUTF8String:argv[1]] stringByStandardizingPath];
        NSString *woodSrc = [[NSString stringWithUTF8String:argv[2]] stringByStandardizingPath];
        NSString *finalDmg = [[NSString stringWithUTF8String:argv[3]] stringByStandardizingPath];

        NSString *volName = @"Document Letters 2027";
        NSString *mountDir = [NSString stringWithFormat:@"/Volumes/%@", volName];
        NSString *rwDmg = @"/tmp/document_letters_2027_rw.dmg";
        NSFileManager *fm = [NSFileManager defaultManager];

        system("hdiutil detach \"/Volumes/Document Letters 2027\" -force >/dev/null 2>&1 || true");
        [fm removeItemAtPath:rwDmg error:NULL];
        [fm removeItemAtPath:finalDmg error:NULL];

        /* 1. Create 250 MB HFS+ read-write DMG and mount it */
        int rc = system("hdiutil create -size 250m -fs HFS+ -volname \"Document Letters 2027\" -ov /tmp/document_letters_2027_rw.dmg >/dev/null");
        if (rc != 0) { fprintf(stderr, "hdiutil create failed\n"); return 1; }

        rc = system("hdiutil attach -readwrite -noverify -noautoopen /tmp/document_letters_2027_rw.dmg >/dev/null");
        if (rc != 0 || ![fm fileExistsAtPath:mountDir]) { fprintf(stderr, "hdiutil attach failed\n"); return 1; }

        /* 2. Copy "Document Letters.app" and light wood background into the volume */
        NSString *appDst = [mountDir stringByAppendingPathComponent:@"Document Letters.app"];
        NSString *dittoCmd = [NSString stringWithFormat:@"ditto \"%@\" \"%@\"", appSrc, appDst];
        rc = system([dittoCmd UTF8String]);
        if (rc != 0) { fprintf(stderr, "ditto Document Letters.app failed\n"); return 1; }

        NSString *lsCmd = [NSString stringWithFormat:
            @"/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f \"%@\"", appDst];
        system([lsCmd UTF8String]);

        NSString *bgDir = [mountDir stringByAppendingPathComponent:@".background"];
        [fm createDirectoryAtPath:bgDir withIntermediateDirectories:YES attributes:nil error:NULL];
        NSString *bgDst = [bgDir stringByAppendingPathComponent:@"wood.png"];
        [fm copyItemAtPath:woodSrc toPath:bgDst error:NULL];

        /* 3. Create 41 red glass tile files:
         *    Top row:       D A S B U R O . C O M  (11 tiles, centered; DASBURO tagged with 7 Finder colors)
         *    Underneath:    2 0 2 7                (4 tiles, centered)
         *    (generous wood space between top banner and keyboard)
         *    Keyboard rows: Q W E R T Z U I O P    (10 tiles, German QWERTZ)
         *                   A S D F G H J K L      (9 tiles, staggered)
         *                   [Shift App] Y X C V B N M  (Shift at x=129, Y..M at 207..675)
         */
        NSMutableArray *placements = [NSMutableArray array];
        const int W = 960;
        const int H = 664;
        const int stepX = 78;

        NSArray *brandExts = @[@"_D", @"_A", @"_S", @"_B", @"_U", @"_R", @"_O", @"_-", @"_C", @"_O", @"_M"];
        int brandStartX = (W - ((int)[brandExts count] - 1) * stepX) / 2; /* 90..870 */
        for (NSUInteger i = 0; i < [brandExts count]; i++) {
            [placements addObject:@[brandExts[i], @(brandStartX + (int)i * stepX), @(86)]];
        }

        NSArray *yearExts = @[@"_2", @"_0", @"_2", @"_7"];
        int yearStartX = (W - ((int)[yearExts count] - 1) * stepX) / 2; /* 363..597 */
        for (NSUInteger i = 0; i < [yearExts count]; i++) {
            [placements addObject:@[yearExts[i], @(yearStartX + (int)i * stepX), @(176)]];
        }

        NSArray *row1 = @[@"_Q",@"_W",@"_E",@"_R",@"_T",@"_Z",@"_U",@"_I",@"_O",@"_P"];
        int r1StartX = (W - ((int)[row1 count] - 1) * stepX) / 2; /* 129..831 */
        for (NSUInteger c = 0; c < [row1 count]; c++) {
            [placements addObject:@[row1[c], @(r1StartX + (int)c * stepX), @(388)]];
        }

        NSArray *row2 = @[@"_A",@"_S",@"_D",@"_F",@"_G",@"_H",@"_J",@"_K",@"_L"];
        int r2StartX = r1StartX + (stepX / 2); /* 168..792 */
        for (NSUInteger c = 0; c < [row2 count]; c++) {
            [placements addObject:@[row2[c], @(r2StartX + (int)c * stepX), @(476)]];
        }

        NSArray *row3 = @[@"_Y",@"_X",@"_C",@"_V",@"_B",@"_N",@"_M"];
        int r3StartX = r1StartX + stepX; /* 207..675 (Shift key sits left of Y at x=129) */
        for (NSUInteger c = 0; c < [row3 count]; c++) {
            [placements addObject:@[row3[c], @(r3StartX + (int)c * stepX), @(564)]];
        }

        NSMutableString *coordList = [NSMutableString stringWithString:@"{"];
        for (NSUInteger i = 0; i < [placements count]; i++) {
            NSArray *p = placements[i];
            NSString *ext = p[0];
            /* Unique invisible stem (1..30 hair spaces) + hidden .xx extension */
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

        /* 4. Apply Finder .DS_Store layout using `tell disk volName` -> `container window`
         *    so it ALWAYS targets the DMG window regardless of other open Finder windows.
         */
        NSString *appleScript = [NSString stringWithFormat:
            @"set volAlias to POSIX file \"%@\" as alias\n"
            @"set bgAlias to POSIX file \"%@\" as alias\n"
            @"set coords to %@\n"
            @"tell application \"Finder\"\n"
            @"  tell disk \"%@\"\n"
            @"    open\n"
            @"    delay 1.2\n"
            @"    set w to container window\n"
            @"    set current view of w to icon view\n"
            @"    set toolbar visible of w to false\n"
            @"    set statusbar visible of w to false\n"
            @"    set bounds of w to {160, 120, %d, %d}\n"
            @"    set opts to icon view options of w\n"
            @"    set arrangement of opts to not arranged\n"
            @"    set icon size of opts to 78\n"
            @"    set text size of opts to 10\n"
            @"    set shows item info of opts to false\n"
            @"    set background picture of opts to bgAlias\n"
            @"    delay 0.8\n"
            @"    set allNames to name of every item of volAlias\n"
            @"    repeat with nm in allNames\n"
            @"      set s to (nm as text)\n"
            @"      try\n"
            @"        if s starts with \"Document Letters\" then\n"
            @"          set position of item s of volAlias to {129, 564}\n"
            @"        else\n"
            @"          set idx to (length of s) - 3\n"
            @"          if idx ≥ 1 and idx ≤ (count of coords) then\n"
            @"            set position of item s of volAlias to item idx of coords\n"
            @"            -- Apply distinct Finder color tags to DASBURO letters (idx 1..7)\n"
            @"            if idx = 1 then set label index of item s of volAlias to 2\n"
            @"            if idx = 2 then set label index of item s of volAlias to 1\n"
            @"            if idx = 3 then set label index of item s of volAlias to 3\n"
            @"            if idx = 4 then set label index of item s of volAlias to 6\n"
            @"            if idx = 5 then set label index of item s of volAlias to 4\n"
            @"            if idx = 6 then set label index of item s of volAlias to 5\n"
            @"            if idx = 7 then set label index of item s of volAlias to 7\n"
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
            mountDir, bgDst, coordList, volName, 160 + W, 120 + H + 28];

        NSString *scptFile = @"/tmp/style_dl_2027_dmg.applescript";
        [appleScript writeToFile:scptFile atomically:YES encoding:NSUTF8StringEncoding error:NULL];
        rc = system("osascript /tmp/style_dl_2027_dmg.applescript");
        [fm removeItemAtPath:scptFile error:NULL];
        if (rc != 0) { fprintf(stderr, "osascript styling failed\n"); return 1; }

        /* 5. Detach so Finder finishes flushing .DS_Store, then remount -nobrowse to inject vstl='icnv' */
        sleep(1);
        system("sync");
        rc = system("hdiutil detach \"/Volumes/Document Letters 2027\" >/dev/null");
        if (rc != 0) system("hdiutil detach \"/Volumes/Document Letters 2027\" -force >/dev/null");

        rc = system("hdiutil attach -readwrite -noverify -noautoopen -nobrowse /tmp/document_letters_2027_rw.dmg >/dev/null");
        if (rc == 0) {
            NSString *dsPath = [mountDir stringByAppendingPathComponent:@".DS_Store"];
            if (injectVstlIconView(dsPath)) {
                printf("Injected vstl=icnv into .DS_Store\n");
            } else {
                fprintf(stderr, "Warning: could not inject vstl=icnv into %s\n", [dsPath UTF8String]);
            }
            /* Bless the volume root as the auto-open folder when double-clicking the DMG */
            system("bless --folder \"/Volumes/Document Letters 2027\" --openfolder \"/Volumes/Document Letters 2027\" >/dev/null 2>&1 || true");
            system("sync");
            rc = system("hdiutil detach \"/Volumes/Document Letters 2027\" >/dev/null");
            if (rc != 0) system("hdiutil detach \"/Volumes/Document Letters 2027\" -force >/dev/null");
        }

        NSString *convCmd = [NSString stringWithFormat:
            @"hdiutil convert \"%@\" -format UDZO -imagekey zlib-level=9 -o \"%@\" >/dev/null",
            rwDmg, finalDmg];
        rc = system([convCmd UTF8String]);
        [fm removeItemAtPath:rwDmg error:NULL];
        if (rc != 0) { fprintf(stderr, "hdiutil convert failed\n"); return 1; }

        printf("Created %s (DASBURO.COM + 2027 + QWERTZ keyboard + Shift app on light wood)\n", [finalDmg UTF8String]);
    }
    return 0;
}
