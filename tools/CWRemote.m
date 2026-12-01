// CWRemote: tiny SpringBoard helper so the mini can wake/unlock/lock the SE for USB screenshots.
// Triggers (Darwin notifications, post with `notifyutil -p <name>` or cwremote):
//   com.clickwheel.wake    backlight on (shows the lock screen)
//   com.clickwheel.unlock  backlight on + unlock to the home screen
//   com.clickwheel.home    simulate a home-button press
//   com.clickwheel.lock    lock the device
//   com.clickwheel.pageN   scroll the home screen to page N (0, 1, 2)
//   com.clickwheel.openapp open the Clickwheel app
//   com.clickwheel.shot    capture the screen to /var/mobile/Library/cw-shot.png
//   com.clickwheel.mediatoggle / medianext   lock-screen media commands via MediaRemote
// Loaded only into SpringBoard (CWRemote.plist filter). Removed by scripts/revert.sh.
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <notify.h>
#include <dlfcn.h>

static id shared(const char *cls) {
    Class c = objc_getClass(cls);
    return c ? ((id(*)(id, SEL))objc_msgSend)(c, sel_registerName("sharedInstance")) : nil;
}

static void wake(void) {
    id bl = shared("SBBacklightController");
    SEL s = sel_registerName("turnOnScreenFullyWithBacklightSource:");
    if ([bl respondsToSelector:s]) ((void(*)(id, SEL, NSInteger))objc_msgSend)(bl, s, 1);
}

static void unlock(void) {
    wake();
    id lsm = shared("SBLockScreenManager");
    SEL s = sel_registerName("unlockUIFromSource:withOptions:");
    if ([lsm respondsToSelector:s]) ((BOOL(*)(id, SEL, int, id))objc_msgSend)(lsm, s, 17, nil);
}

static void home(void) {
    id app = [UIApplication sharedApplication];
    SEL s = sel_registerName("_simulateHomeButtonPress");
    if ([app respondsToSelector:s]) ((void(*)(id, SEL))objc_msgSend)(app, s);
}

static void lockDevice(void) {
    id app = [UIApplication sharedApplication];
    SEL s = sel_registerName("_simulateLockButtonPress");
    if ([app respondsToSelector:s]) ((void(*)(id, SEL))objc_msgSend)(app, s);
}

// Scroll the home screen to page `idx` (0-based). Only calls selectors that exist; logs which ones did.
static void goPage(NSInteger idx) {
    NSMutableString *log = [NSMutableString string];
    id ic = shared("SBIconController");
    id root = nil;
    for (NSString *n in @[@"_rootFolderController", @"rootFolderController"]) {
        SEL s = NSSelectorFromString(n);
        if (!root && [ic respondsToSelector:s]) { root = ((id(*)(id, SEL))objc_msgSend)(ic, s); [log appendFormat:@"root via %@\n", n]; }
    }
    SEL set = NSSelectorFromString(@"setCurrentPageIndex:animated:");
    if (root && [root respondsToSelector:set]) {
        ((BOOL(*)(id, SEL, NSInteger, BOOL))objc_msgSend)(root, set, idx, NO);
        [log appendFormat:@"page -> %ld\n", (long)idx];
    } else [log appendFormat:@"no page selector on %@\n", root];
    [log writeToFile:@"/var/mobile/Library/cwremote.log" atomically:YES encoding:NSUTF8StringEncoding error:nil];
}

// Write the classes named in /var/mobile/Library/cwremote-dump.txt (whitespace separated), with every
// method and its type encoding, to /var/mobile/Library/cwremote-icons.log.
static void dumpLiveIcons(void) {
    NSMutableString *log = [NSMutableString string];
    NSString *want = [NSString stringWithContentsOfFile:@"/var/mobile/Library/cwremote-dump.txt" encoding:NSUTF8StringEncoding error:nil];
    NSArray *terms = [want componentsSeparatedByCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    unsigned int n = 0;
    Class *all = objc_copyClassList(&n);
    for (unsigned int i = 0; i < n; i++) {
        NSString *cn = NSStringFromClass(all[i]);
        BOOL hit = NO;
        for (NSString *term in terms) if ([cn isEqualToString:term]) hit = YES;
        if (!hit) continue;
        [log appendFormat:@"%@ : %@\n", cn, NSStringFromClass(class_getSuperclass(all[i]))];
        for (int meta = 0; meta < 2; meta++) {
            unsigned int m = 0;
            Method *ms = class_copyMethodList(meta ? object_getClass(all[i]) : all[i], &m);
            for (unsigned int j = 0; j < m; j++) [log appendFormat:@"  %s%s  %s\n", meta ? "+" : "-", sel_getName(method_getName(ms[j])), method_getTypeEncoding(ms[j])];
            free(ms);
        }
    }
    free(all);
    [log writeToFile:@"/var/mobile/Library/cwremote-icons.log" atomically:YES encoding:NSUTF8StringEncoding error:nil];
}

// Whole-screen capture from SpringBoard (works without USB): /var/mobile/Library/cw-shot.png
extern UIImage *_UICreateScreenUIImage(void);
static void shot(void) {
    UIImage *img = _UICreateScreenUIImage();
    NSData *png = img ? UIImagePNGRepresentation(img) : nil;
    [png writeToFile:@"/var/mobile/Library/cw-shot.png" atomically:YES];
}

// Send a media command the way the lock-screen buttons do (MediaRemote): 2 = toggle play/pause, 4 = next.
static void media(unsigned int cmd) {
    void *h = dlopen("/System/Library/PrivateFrameworks/MediaRemote.framework/MediaRemote", RTLD_NOW);
    Boolean (*send)(unsigned int, id) = h ? (Boolean (*)(unsigned int, id))dlsym(h, "MRMediaRemoteSendCommand") : NULL;
    if (send) send(cmd, nil);
}

// Open the Clickwheel app (for remote checks without touching the phone).
static void openClickwheel(void) {
    id app = [UIApplication sharedApplication];
    SEL s = sel_registerName("launchApplicationWithIdentifier:suspended:");
    if ([app respondsToSelector:s]) ((BOOL(*)(id, SEL, id, BOOL))objc_msgSend)(app, s, @"com.ak.clickwheel", NO);
}

static void reg(const char *name, void (^fn)(void)) {
    int t = 0;
    notify_register_dispatch(name, &t, dispatch_get_main_queue(), ^(int token) { @try { fn(); } @catch (NSException *e) {} });
}

__attribute__((constructor)) static void cwremote_init(void) {
    if (![[[NSBundle mainBundle] bundleIdentifier] isEqualToString:@"com.apple.springboard"]) return;
    reg("com.clickwheel.wake", ^{ wake(); });
    reg("com.clickwheel.unlock", ^{ unlock(); });
    reg("com.clickwheel.home", ^{ home(); });
    reg("com.clickwheel.lock", ^{ lockDevice(); });
    reg("com.clickwheel.page0", ^{ goPage(0); });
    reg("com.clickwheel.page1", ^{ goPage(1); });
    reg("com.clickwheel.page2", ^{ goPage(2); });
    reg("com.clickwheel.dumpicons", ^{ dumpLiveIcons(); });
    reg("com.clickwheel.openapp", ^{ openClickwheel(); });
    reg("com.clickwheel.shot", ^{ shot(); });
    reg("com.clickwheel.mediatoggle", ^{ media(2); });
    reg("com.clickwheel.medianext", ^{ media(4); });
}
