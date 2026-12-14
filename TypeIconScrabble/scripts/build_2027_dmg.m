#import <Cocoa/Cocoa.h>

/*
 * Builds TypeIconScrabble-2027.dmg containing:
 *   - TypeIconScrabble.app (bottom-left)
 *   - "2 0 2 7" tiles centered across the top (.2-, .0-, .2-, .7-)
 *   - A..Z tiles in 3 centered rows along the bottom (.A- .. .Z-)
 *
 * Usage: build_2027_dmg <path/to/TypeIconScrabble.app> <out.dmg>
 */
int main(int argc, const char *argv[]) {
    @autoreleasepool {
        if (argc < 3) {
            fprintf(stderr, "Usage: %s <TypeIconScrabble.app> <out.dmg>\n", argv[0]);
            return 1;
        }
        NSString *appSrc = [[NSString stringWithUTF8String:argv[1]] stringByStandardizingPath];
        NSString *finalDmg = [[NSString stringWithUTF8String:argv[2]] stringByStandardizingPath];

        NSString *volName = @"TypeIconScrabble 2027";
        NSString *mountDir = [NSString stringWithFormat:@"/Volumes/%@", volName];
        NSString *rwDmg = @"/tmp/typeiconscrabble_2027_rw.dmg";
        NSFileManager *fm = [NSFileManager defaultManager];

        system("hdiutil detach \"/Volumes/TypeIconScrabble 2027\" -force >/dev/null 2>&1 || true");
        [fm removeItemAtPath:rwDmg error:NULL];
        [fm removeItemAtPath:finalDmg error:NULL];

        int rc = system("hdiutil create -size 20m -fs HFS+ -volname \"TypeIconScrabble 2027\" -ov /tmp/typeiconscrabble_2027_rw.dmg >/dev/null");
        if (rc != 0) { fprintf(stderr, "hdiutil create failed\n"); return 1; }

        rc = system("hdiutil attach -readwrite -noverify -noautoopen /tmp/typeiconscrabble_2027_rw.dmg >/dev/null");
        if (rc != 0 || ![fm fileExistsAtPath:mountDir]) { fprintf(stderr, "hdiutil attach failed\n"); return 1; }

        NSString *appDst = [mountDir stringByAppendingPathComponent:@"TypeIconScrabble.app"];
        NSString *dittoCmd = [NSString stringWithFormat:@"ditto \"%@\" \"%@\"", appSrc, appDst];
        rc = system([dittoCmd UTF8String]);
        if (rc != 0) { fprintf(stderr, "ditto TypeIconScrabble.app failed\n"); return 1; }

        NSString *lsCmd = [NSString stringWithFormat:
            @"/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f \"%@\"", appDst];
        system([lsCmd UTF8String]);

        NSMutableArray *placements = [NSMutableArray array];
        const int W = 920;
        const int stepX = 80;

        NSArray *topChars = @[@"2", @"0", @"2", @"7"];
        int topStartX = (W - (3 * stepX)) / 2;
        for (NSUInteger i = 0; i < [topChars count]; i++) {
            [placements addObject:@[topChars[i], @(topStartX + (int)i * stepX), @(96)]];
        }

        NSArray *rows = @[
            @[@"A",@"B",@"C",@"D",@"E",@"F",@"G",@"H",@"I"],
            @[@"J",@"K",@"L",@"M",@"N",@"O",@"P",@"Q",@"R"],
            @[@"S",@"T",@"U",@"V",@"W",@"X",@"Y",@"Z"]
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
            NSString *ch = p[0];
            NSMutableString *stem = [NSMutableString string];
            for (NSUInteger k = 0; k <= i; k++) [stem appendString:@"\u200A"];
            NSString *fname = [NSString stringWithFormat:@"%@.%@-", stem, ch];
            NSString *fpath = [mountDir stringByAppendingPathComponent:fname];
            [@"" writeToFile:fpath atomically:YES encoding:NSUTF8StringEncoding error:NULL];
            [fm setAttributes:@{ NSFileExtensionHidden: @YES } ofItemAtPath:fpath error:NULL];

            if (i > 0) [coordList appendString:@", "];
            [coordList appendFormat:@"{%@, %@}", p[1], p[2]];
        }
        [coordList appendString:@"}"];

        NSString *appleScript = [NSString stringWithFormat:
            @"set volAlias to POSIX file \"%@\" as alias\n"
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
            @"  delay 0.6\n"
            @"  set allNames to name of every item of volAlias\n"
            @"  repeat with nm in allNames\n"
            @"    set s to (nm as text)\n"
            @"    try\n"
            @"      if s starts with \"TypeIconScrabble\" then\n"
            @"        set position of item s of volAlias to {76, 445}\n"
            @"      else\n"
            @"        set idx to (length of s) - 3\n"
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
            mountDir, coordList, 160 + W, 120 + 540 + 28];

        NSString *scptFile = @"/tmp/style_ts_2027_dmg.applescript";
        [appleScript writeToFile:scptFile atomically:YES encoding:NSUTF8StringEncoding error:NULL];
        rc = system("osascript /tmp/style_ts_2027_dmg.applescript");
        [fm removeItemAtPath:scptFile error:NULL];
        if (rc != 0) { fprintf(stderr, "osascript styling failed\n"); return 1; }

        system("sync");
        sleep(1);
        rc = system("hdiutil detach \"/Volumes/TypeIconScrabble 2027\" >/dev/null");
        if (rc != 0) system("hdiutil detach \"/Volumes/TypeIconScrabble 2027\" -force >/dev/null");

        NSString *convCmd = [NSString stringWithFormat:
            @"hdiutil convert \"%@\" -format UDZO -imagekey zlib-level=9 -o \"%@\" >/dev/null",
            rwDmg, finalDmg];
        rc = system([convCmd UTF8String]);
        [fm removeItemAtPath:rwDmg error:NULL];
        if (rc != 0) { fprintf(stderr, "hdiutil convert failed\n"); return 1; }

        printf("Created %s (TypeIconScrabble.app bottom-left + 2027 + A-Z)\n", [finalDmg UTF8String]);
    }
    return 0;
}
