#import <Cocoa/Cocoa.h>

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

        /* 4. Apply Finder .DS_Store layout:
         *    "DASBURO.COM" centered across top, "2 0 2 7" centered underneath
         *    QWERTY keyboard rows below, with "Document Letters.app" (Shift) at {120, 472}
         */
        NSString *appleScript = [NSString stringWithFormat:
            @"set volAlias to POSIX file \"%@\" as alias\n"
            @"set bgAlias to POSIX file \"%@\" as alias\n"
            @"set coords to %@\n"
            @"tell application \"Finder\"\n"
            @"  open volAlias\n"
            @"  delay 1.2\n"
            @"  set w to front Finder window\n"
            @"  set current view of w to icon view\n"
            @"  set toolbar visible of w to false\n"
            @"  set statusbar visible of w to false\n"
            @"  set bounds of w to {160, 120, %d, %d}\n"
            @"  set opts to icon view options of w\n"
            @"  set arrangement of opts to not arranged\n"
            @"  set icon size of opts to 78\n"
            @"  set text size of opts to 10\n"
            @"  set shows item info of opts to false\n"
            @"  set background picture of opts to bgAlias\n"
            @"  delay 0.8\n"
            @"  set allNames to name of every item of volAlias\n"
            @"  repeat with nm in allNames\n"
            @"    set s to (nm as text)\n"
            @"    try\n"
            @"      if s starts with \"Document Letters\" then\n"
            @"        set position of item s of volAlias to {129, 564}\n"
            @"      else\n"
            @"        set idx to (length of s) - 3\n"
            @"        if idx ≥ 1 and idx ≤ (count of coords) then\n"
            @"          set position of item s of volAlias to item idx of coords\n"
            @"          -- Apply distinct Finder color tags to DASBURO letters (idx 1..7)\n"
            @"          if idx = 1 then set label index of item s of volAlias to 2\n"
            @"          if idx = 2 then set label index of item s of volAlias to 1\n"
            @"          if idx = 3 then set label index of item s of volAlias to 3\n"
            @"          if idx = 4 then set label index of item s of volAlias to 6\n"
            @"          if idx = 5 then set label index of item s of volAlias to 4\n"
            @"          if idx = 6 then set label index of item s of volAlias to 5\n"
            @"          if idx = 7 then set label index of item s of volAlias to 7\n"
            @"        end if\n"
            @"      end if\n"
            @"    end try\n"
            @"  end repeat\n"
            @"  update items of w\n"
            @"  delay 1.0\n"
            @"  close w\n"
            @"  open volAlias\n"
            @"  delay 0.8\n"
            @"  close front Finder window\n"
            @"end tell\n",
            mountDir, bgDst, coordList, 160 + W, 120 + H + 28];

        NSString *scptFile = @"/tmp/style_dl_2027_dmg.applescript";
        [appleScript writeToFile:scptFile atomically:YES encoding:NSUTF8StringEncoding error:NULL];
        rc = system("osascript /tmp/style_dl_2027_dmg.applescript");
        [fm removeItemAtPath:scptFile error:NULL];
        if (rc != 0) { fprintf(stderr, "osascript styling failed\n"); return 1; }

        /* 5. Flush, detach, and compress to final read-only UDZO DMG */
        system("sync");
        sleep(1);
        rc = system("hdiutil detach \"/Volumes/Document Letters 2027\" >/dev/null");
        if (rc != 0) system("hdiutil detach \"/Volumes/Document Letters 2027\" -force >/dev/null");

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
