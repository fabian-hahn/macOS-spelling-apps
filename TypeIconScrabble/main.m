#import <Cocoa/Cocoa.h>

@interface TSAppDelegate : NSObject <NSApplicationDelegate> {
    NSWindow *_window;
}
@end

@implementation TSAppDelegate

- (void)applicationDidFinishLaunching:(NSNotification *)note {
    (void)note;
    NSRect r = NSMakeRect(200, 200, 380, 140);
    _window = [[NSWindow alloc] initWithContentRect:r
                                          styleMask:(NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable)
                                            backing:NSBackingStoreBuffered
                                              defer:NO];
    [_window setTitle:@"TypeIconScrabble (.A- .. .Z-)"];

    NSTextField *lbl = [[NSTextField alloc] initWithFrame:NSMakeRect(20, 68, 340, 48)];
    [lbl setBezeled:NO];
    [lbl setDrawsBackground:NO];
    [lbl setEditable:NO];
    [lbl setSelectable:NO];
    [lbl setStringValue:@"26 document types (.A- through .Z-) using pure UTTypeIconText — zero assets, zero badge."];
    [[_window contentView] addSubview:lbl];
    [lbl release];

    NSButton *btn = [[NSButton alloc] initWithFrame:NSMakeRect(95, 20, 190, 32)];
    [btn setTitle:@"Spawn A–Z Tiles Folder"];
    [btn setBezelStyle:NSBezelStylePush];
    [btn setTarget:self];
    [btn setAction:@selector(spawnTiles:)];
    [[_window contentView] addSubview:btn];
    [btn release];

    [_window center];
    [_window makeKeyAndOrderFront:nil];
}

- (void)spawnTiles:(id)sender {
    (void)sender;
    NSString *dir = [NSHomeDirectory() stringByAppendingPathComponent:@"Desktop/TypeIconScrabble-Tiles"];
    NSFileManager *fm = [NSFileManager defaultManager];
    [fm createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:NULL];
    int i;
    for (i = 0; i < 26; i++) {
        char ch = (char)('A' + i);
        NSString *name = [NSString stringWithFormat:@"%02d.%c-", i + 1, ch];
        NSString *p = [dir stringByAppendingPathComponent:name];
        [@"" writeToFile:p atomically:YES encoding:NSUTF8StringEncoding error:NULL];
        [fm setAttributes:[NSDictionary dictionaryWithObject:[NSNumber numberWithBool:YES] forKey:NSFileExtensionHidden]
             ofItemAtPath:p error:NULL];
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
    TSAppDelegate *del = [[TSAppDelegate alloc] init];
    [app setDelegate:del];
    [app run];
    [del release];
    [pool release];
    return 0;
}
