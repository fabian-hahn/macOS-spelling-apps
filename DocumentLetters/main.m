#import <Cocoa/Cocoa.h>

@interface DLAppDelegate : NSObject <NSApplicationDelegate> {
    NSWindow *_window;
}
@end

@implementation DLAppDelegate

- (void)applicationDidFinishLaunching:(NSNotification *)note {
    (void)note;
    [self buildMenu];
    NSRect r = NSMakeRect(260, 260, 380, 84);
    _window = [[NSWindow alloc] initWithContentRect:r
                                          styleMask:(NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable)
                                            backing:NSBackingStoreBuffered
                                              defer:NO];
    [_window setTitle:@"Xmas 2026"];

    NSButton *btn = [[NSButton alloc] initWithFrame:NSZeroRect];
    [btn setTitle:@"Ordner mit allen Buchstaben öffnen"];
    [btn setBezelStyle:NSBezelStylePush];
    /* Large buttons exist from macOS 11; older Macs (10.13+, e.g. Mojave on Intel) get a regular one with a larger font */
    if (@available(macOS 11.0, *)) {
        [btn setControlSize:NSControlSizeLarge];
        [btn setFont:[NSFont systemFontOfSize:[NSFont systemFontSizeForControlSize:NSControlSizeLarge]]];
    } else {
        [btn setControlSize:NSControlSizeRegular];
        [btn setFont:[NSFont systemFontOfSize:15]];
    }
    [btn sizeToFit];
    NSRect bf = [btn frame];
    bf.size.width += 24;
    bf.origin.x = floor((r.size.width - bf.size.width) / 2);
    bf.origin.y = floor((r.size.height - bf.size.height) / 2);
    [btn setFrame:bf];
    [btn setKeyEquivalent:@"\r"];
    [btn setTarget:self];
    [btn setAction:@selector(spawnTiles:)];
    [[_window contentView] addSubview:btn];
    [btn release];

    [_window center];
    [_window makeKeyAndOrderFront:nil];
}

- (void)buildMenu {
    NSMenu *bar = [[NSMenu alloc] initWithTitle:@""];
    NSMenuItem *appItem = [[NSMenuItem alloc] initWithTitle:@"" action:NULL keyEquivalent:@""];
    NSMenu *appMenu = [[NSMenu alloc] initWithTitle:@"Xmas 2026"];
    [appMenu addItemWithTitle:@"Über Xmas 2026"
                       action:@selector(orderFrontStandardAboutPanel:) keyEquivalent:@""];
    [appMenu addItem:[NSMenuItem separatorItem]];
    [appMenu addItemWithTitle:@"Xmas 2026 ausblenden" action:@selector(hide:) keyEquivalent:@"h"];
    [appMenu addItem:[NSMenuItem separatorItem]];
    [appMenu addItemWithTitle:@"Xmas 2026 beenden" action:@selector(terminate:) keyEquivalent:@"q"];
    [appItem setSubmenu:appMenu];
    [bar addItem:appItem];

    NSMenuItem *winItem = [[NSMenuItem alloc] initWithTitle:@"" action:NULL keyEquivalent:@""];
    NSMenu *winMenu = [[NSMenu alloc] initWithTitle:@"Fenster"];
    [winMenu addItemWithTitle:@"Schließen" action:@selector(performClose:) keyEquivalent:@"w"];
    [winMenu addItemWithTitle:@"Im Dock ablegen" action:@selector(performMiniaturize:) keyEquivalent:@"m"];
    [winItem setSubmenu:winMenu];
    [bar addItem:winItem];

    [NSApp setMainMenu:bar];
    [NSApp setWindowsMenu:winMenu];
    [appMenu release]; [appItem release]; [winMenu release]; [winItem release]; [bar release];
}

- (void)spawnTiles:(id)sender {
    (void)sender;
    NSString *dir = [NSHomeDirectory() stringByAppendingPathComponent:@"Desktop/Xmas2026-Tiles"];
    NSFileManager *fm = [NSFileManager defaultManager];
    [fm createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:NULL];
    int i;
    for (i = 0; i < 26; i++) {
        char ch = (char)('A' + i);
        NSString *name = [NSString stringWithFormat:@"%02d.%c_", i + 1, ch];
        NSString *p = [dir stringByAppendingPathComponent:name];
        [@"" writeToFile:p atomically:YES encoding:NSUTF8StringEncoding error:NULL];
        [fm setAttributes:[NSDictionary dictionaryWithObject:[NSNumber numberWithBool:YES] forKey:NSFileExtensionHidden]
             ofItemAtPath:p error:NULL];
    }
    for (i = 0; i < 10; i++) {
        NSString *name = [NSString stringWithFormat:@"%02d.%d_", 27 + i, i];
        NSString *p = [dir stringByAppendingPathComponent:name];
        [@"" writeToFile:p atomically:YES encoding:NSUTF8StringEncoding error:NULL];
        [fm setAttributes:[NSDictionary dictionaryWithObject:[NSNumber numberWithBool:YES] forKey:NSFileExtensionHidden]
             ofItemAtPath:p error:NULL];
    }
    {
        /* punctuation (. , ! -) and German letters Ä Ö Ü ẞ */
        NSArray *more = [NSArray arrayWithObjects:@"37.dot_", @"38.komma_", @"39.!_", @"40.enhyp_",
                         @"41.AE_", @"42.OE_", @"43.UE_", @"44.SZ_", nil];
        for (i = 0; i < (int)[more count]; i++) {
            NSString *p = [dir stringByAppendingPathComponent:[more objectAtIndex:(NSUInteger)i]];
            [@"" writeToFile:p atomically:YES encoding:NSUTF8StringEncoding error:NULL];
            [fm setAttributes:[NSDictionary dictionaryWithObject:[NSNumber numberWithBool:YES] forKey:NSFileExtensionHidden]
                 ofItemAtPath:p error:NULL];
        }
    }
    [[NSWorkspace sharedWorkspace] openURL:[NSURL fileURLWithPath:dir]];
}

- (BOOL)application:(NSApplication *)sender openFile:(NSString *)filename {
    (void)sender; (void)filename;
    return YES;
}

- (BOOL)applicationShouldTerminateAfterLastWindowClosed:(NSApplication *)sender {
    (void)sender;
    return YES;
}

- (void)dealloc {
    [_window release];
    [super dealloc];
}

@end

int main(int argc, const char *argv[]) {
    (void)argc; (void)argv;
    NSAutoreleasePool *pool = [[NSAutoreleasePool alloc] init];
    NSApplication *app = [NSApplication sharedApplication];
    [app setActivationPolicy:NSApplicationActivationPolicyRegular];
    DLAppDelegate *del = [[DLAppDelegate alloc] init];
    [app setDelegate:del];
    [app run];
    [del release];
    [pool release];
    return 0;
}
