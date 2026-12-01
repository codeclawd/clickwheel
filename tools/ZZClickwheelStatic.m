// ZZClickwheelStatic: stop the live Clock and Calendar icons from drawing over the Clickwheel word icons.
// Found by runtime dump (2026-11-03) and checked on the SE:
// - Clock: SBClockApplicationIcon overrides -iconImageViewClassForLocation: to use the animated clock view.
//   That override is pointed back at SBApplicationIcon's implementation, so the themed word image shows.
// - Calendar: its app icon is a blank white square with the date drawn on, and SnowBoard does not theme
//   it, so -generateIconImageWithInfo: / -unmaskedIconImageWithInfo: return the theme's "calendar" image.
// The ZZ name loads this after SnowBoard. Loaded only into SpringBoard.
// Log: /var/mobile/Library/clickwheel-static.log. Removed by scripts/revert.sh.
#import <UIKit/UIKit.h>
#import <objc/runtime.h>

static void unoverride(NSMutableString *log, const char *sub, const char *base, const char *selName) {
    Class s = objc_getClass(sub), b = objc_getClass(base);
    SEL sel = sel_registerName(selName);
    if (!s || !b) { [log appendFormat:@"skip %s (class missing)\n", sub]; return; }
    Method own = NULL;
    unsigned int n = 0;
    Method *ms = class_copyMethodList(s, &n);  // only methods the subclass itself defines
    for (unsigned int i = 0; i < n; i++) if (method_getName(ms[i]) == sel) own = ms[i];
    free(ms);
    Method parent = class_getInstanceMethod(b, sel);
    if (!own || !parent) { [log appendFormat:@"skip %s %s (own=%p parent=%p)\n", sub, selName, own, parent]; return; }
    method_setImplementation(own, method_getImplementation(parent));
    [log appendFormat:@"static %s %s\n", sub, selName];
}

// Calendar's own app icon is a blank white square (iOS draws the date onto it), and SnowBoard does not
// theme it through these methods, so return the theme's "calendar" word image directly. The struct
// argument (icon image info) arrives in FP registers on arm64 and is simply not read here.
static UIImage *calendarWord(void) {
    static UIImage *img;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSData *d = [NSData dataWithContentsOfFile:@"/Library/Themes/Clickwheel.theme/IconBundles/com.apple.mobilecal@2x.png"];
        img = d ? [UIImage imageWithData:d scale:2.0] : nil;
    });
    return img;
}
static IMP origGenerate, origUnmasked;
static id cwGenerate(id self, SEL _cmd) { UIImage *i = calendarWord(); return i ?: ((id(*)(id, SEL))origGenerate)(self, _cmd); }
static id cwUnmasked(id self, SEL _cmd) { UIImage *i = calendarWord(); return i ?: ((id(*)(id, SEL))origUnmasked)(self, _cmd); }

static void replaceOwn(NSMutableString *log, const char *cls, const char *selName, IMP imp, IMP *orig) {
    Class c = objc_getClass(cls);
    SEL sel = sel_registerName(selName);
    unsigned int n = 0;
    Method own = NULL;
    Method *ms = c ? class_copyMethodList(c, &n) : NULL;
    for (unsigned int i = 0; i < n; i++) if (method_getName(ms[i]) == sel) own = ms[i];
    free(ms);
    if (!own) { [log appendFormat:@"skip %s %s\n", cls, selName]; return; }
    *orig = method_setImplementation(own, imp);
    [log appendFormat:@"word image %s %s\n", cls, selName];
}

__attribute__((constructor)) static void clickwheel_static_init(void) {
    if (![[[NSBundle mainBundle] bundleIdentifier] isEqualToString:@"com.apple.springboard"]) return;
    NSMutableString *log = [NSMutableString string];
    unoverride(log, "SBClockApplicationIcon", "SBApplicationIcon", "iconImageViewClassForLocation:");
    replaceOwn(log, "SBCalendarApplicationIcon", "generateIconImageWithInfo:", (IMP)cwGenerate, &origGenerate);
    replaceOwn(log, "SBCalendarApplicationIcon", "unmaskedIconImageWithInfo:", (IMP)cwUnmasked, &origUnmasked);
    [log appendFormat:@"calendar image %@\n", calendarWord() ? @"loaded" : @"MISSING"];
    [log writeToFile:@"/var/mobile/Library/clickwheel-static.log" atomically:YES encoding:NSUTF8StringEncoding error:nil];
}
