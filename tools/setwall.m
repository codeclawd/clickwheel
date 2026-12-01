// setwall: set the iOS 13 lock + home wallpaper from an image file, via SpringBoardUIServices.
// Usage: setwall <image> [lock|home|both] [single]   (default both; single = SBSUIWallpaperSetImage)
// The symbol is looked up at runtime so a missing/renamed function is a clean error, not a crash.
#import <UIKit/UIKit.h>
#include <dlfcn.h>
#import <objc/message.h>

typedef void (*SetImagesFn)(NSDictionary *images, NSDictionary *options, int locations, int style);
typedef void (*SetImageFn)(UIImage *image, NSDictionary *options, int locations);

int main(int argc, char **argv) {
    @autoreleasepool {
        if (argc < 2) { fprintf(stderr, "usage: setwall <image> [lock|home|both]\n"); return 2; }
        NSData *data = [NSData dataWithContentsOfFile:[NSString stringWithUTF8String:argv[1]]];
        UIImage *img = data ? [UIImage imageWithData:data scale:2.0] : nil;
        if (!img) { fprintf(stderr, "cannot read image\n"); return 3; }
        int loc = 3;
        if (argc > 2 && !strcmp(argv[2], "lock")) loc = 1;
        if (argc > 2 && !strcmp(argv[2], "home")) loc = 2;
        void *h = dlopen("/System/Library/PrivateFrameworks/SpringBoardUIServices.framework/SpringBoardUIServices", RTLD_NOW);
        if (!h) { fprintf(stderr, "dlopen failed: %s\n", dlerror()); return 4; }
        SetImagesFn setImages = (SetImagesFn)dlsym(h, "SBSUIWallpaperSetImages");
        SetImageFn setImage = (SetImageFn)dlsym(h, "SBSUIWallpaperSetImage");
        printf("SBSUIWallpaperSetImages=%p SBSUIWallpaperSetImage=%p size=%.0fx%.0f@%.0f\n",
               (void *)setImages, (void *)setImage, img.size.width, img.size.height, img.scale);
        dlopen("/System/Library/PrivateFrameworks/SpringBoardFoundation.framework/SpringBoardFoundation", RTLD_NOW);
        Class optCls = NSClassFromString(@"SBFWallpaperOptions");
        if (!optCls) { fprintf(stderr, "SBFWallpaperOptions not found\n"); return 6; }
        id opts = [[optCls alloc] init];
        // Still wallpaper: no parallax, no zoom; the image is exactly the screen.
        if ([opts respondsToSelector:@selector(setName:)]) [opts performSelector:@selector(setName:) withObject:@"clickwheel"];
        SEL sp = NSSelectorFromString(@"setParallaxFactor:");
        if ([opts respondsToSelector:sp]) ((void(*)(id, SEL, double))objc_msgSend)(opts, sp, 0.0);
        SEL sz = NSSelectorFromString(@"setZoomScale:");
        if ([opts respondsToSelector:sz]) ((void(*)(id, SEL, double))objc_msgSend)(opts, sz, 1.0);
        printf("options=%s\n", [[opts description] UTF8String]);
        BOOL single = argc > 3 && !strcmp(argv[3], "single");
        if (single && setImage) {
            setImage(img, (NSDictionary *)opts, loc);
        } else if (setImages) {
            setImages(@{@"light": img, @"dark": img}, @{@"light": opts, @"dark": opts}, loc, 1);
        } else if (setImage) {
            setImage(img, opts, loc);
        } else { fprintf(stderr, "no wallpaper symbol found\n"); return 5; }
        [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:1.5]];
        printf("ok\n");
    }
    return 0;
}
