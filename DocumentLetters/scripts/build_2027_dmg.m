#import <Cocoa/Cocoa.h>

/*
 * Builds DocumentLetters-2027.dmg containing:
 *   - "2 0 2 7" shiny red glass tiles centered across the top (.22, .00, .22, .77)
 *   - A..Z shiny red glass tiles in 3 centered rows along the bottom (.aa .. .zz)
 *   - "Document Letters.app" (almost invisible icon!) tucked at bottom-left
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

        /* 3. Create 30 red glass tile files:
         *    Top centered: 2 0 2 7 (.22, .00, .22, .77)
         *    Bottom 3 rows: A..I (9), J..R (9), S..Z (8) (.aa .. .zz)
         *    App icon moved to left side, bottom: (76, 445)
         */
        NSMutableArray *placements = [NSMutableArray array];
        const int W = 920;
        const int stepX = 80;

        NSArray *topExts = @[@"222", @"000", @"222", @"777"];
        int topStartX = (W - (3 * stepX)) / 2; /* 340, 420, 500, 580 */
        for (NSUInteger i = 0; i < [topExts count]; i++) {
            [placements addObject:@[topExts[i], @(topStartX + (int)i * stepX), @(96)]];
        }

        NSArray *rows = @[
            @[@"aaa",@"bbb",@"ccc",@"ddd",@"eee",@"fff",@"ggg",@"hhh",@"iii"],
            @[@"jjj",@"kkk",@"lll",@"mmm",@"nnn",@"ooo",@"ppp",@"qqq",@"rrr"],
            @[@"sss",@"ttt",@"uuu",@"vvv",@"www",@"xxx",@"yyy",@"zzz"]
        ];
        int rowYs[3] = { 265, 355, 445 };
        for (NSUInteger r = 0; r < 3; r++) {
            NSArray *row = rows[r];
            int startX = (W - ((int)[row count] - 1) * stepX) / 2;
            for (NSUInteger c = 0; c < [row count]; c++) {
                [placements addObject:@[row[c], @(startX + (int)c * stepX), @(rowYs[r])]];
            }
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
         *    "Document Letters.app" at left side, bottom {76, 445}
         *    "2 0 2 7" centered at top
         *    "A..Z" in 3 centered rows at bottom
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
            @"  set icon size of opts to 64\n"
            @"  set text size of opts to 10\n"
            @"  set shows item info of opts to false\n"
            @"  set background picture of opts to bgAlias\n"
            @"  delay 0.8\n"
            @"  set allNames to name of every item of volAlias\n"
            @"  repeat with nm in allNames\n"
            @"    set s to (nm as text)\n"
            @"    try\n"
            @"      if s starts with \"Document Letters\" then\n"
            @"        set position of item s of volAlias to {76, 445}\n"
            @"      else\n"
            @"        set idx to (length of s) - 4\n"
            @"        if idx ≥ 1 and idx ≤ (count of coords) then\n"
            @"          set position of item s of volAlias to item idx of coords\n"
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
            mountDir, bgDst, coordList, 160 + W, 120 + 540 + 28];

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

        printf("Created %s (Document Letters.app bottom-left + 2027 + A-Z on light wood)\n", [finalDmg UTF8String]);
    }
    return 0;
}
