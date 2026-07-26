#import <UIKit/UIKit.h>
#import <CoreFoundation/CoreFoundation.h>
#import <dlfcn.h>
#import <unistd.h>
#include <math.h>
#import "app_common.h"
#import "al_theme.h"
#import "catalog_vc.h"
#import "downloads_vc.h"
#import "library_vc.h"
#import "watching_vc.h"

/* draw icons in accent red; source-in recolor turns into squares on ios 6 */
static UIImage *ALTabMask(void (^draw)(CGContextRef ctx, CGRect rect)) {
    CGFloat side = 30.0f;
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(side, side), NO, 0.0f);
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    [ALAccent() setFill];
    [ALAccent() setStroke];
    draw(ctx, CGRectMake(0, 0, side, side));
    UIImage *image = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return image;
}

static UIImage *ALTabIconFeatured(void) {
    static UIImage *image;
    if (image) return image;
    image = [ALTabMask(^(CGContextRef ctx, CGRect rect) {
        (void)ctx;
        CGFloat cx = CGRectGetMidX(rect);
        CGFloat cy = CGRectGetMidY(rect) + 1.0f;
        CGFloat rOuter = 12.0f;
        CGFloat rInner = 5.2f;
        UIBezierPath *path = [UIBezierPath bezierPath];
        for (NSInteger i = 0; i < 10; i++) {
            CGFloat angle = -M_PI_2 + i * (M_PI / 5.0f);
            CGFloat radius = (i % 2 == 0) ? rOuter : rInner;
            CGPoint point = CGPointMake(cx + cosf(angle) * radius, cy + sinf(angle) * radius);
            if (i == 0) [path moveToPoint:point];
            else [path addLineToPoint:point];
        }
        [path closePath];
        [path fill];
    }) retain];
    return image;
}

static UIImage *ALTabIconWatching(void) {
    static UIImage *image;
    if (image) return image;
    image = [ALTabMask(^(CGContextRef ctx, CGRect rect) {
        (void)ctx; (void)rect;
        UIBezierPath *eye = [UIBezierPath bezierPathWithOvalInRect:
                             CGRectMake(3.0f, 9.0f, 24.0f, 13.0f)];
        eye.lineWidth = 2.0f;
        [eye stroke];
        UIBezierPath *pupil = [UIBezierPath bezierPathWithOvalInRect:
                               CGRectMake(11.5f, 11.5f, 7.0f, 8.0f)];
        [pupil fill];
    }) retain];
    return image;
}

static UIImage *ALTabIconDownloads(void) {
    static UIImage *image;
    if (image) return image;
    image = [ALTabMask(^(CGContextRef ctx, CGRect rect) {
        (void)ctx; (void)rect;
        UIBezierPath *arrow = [UIBezierPath bezierPath];
        [arrow moveToPoint:CGPointMake(15.0f, 4.0f)];
        [arrow addLineToPoint:CGPointMake(15.0f, 16.0f)];
        arrow.lineWidth = 2.4f;
        arrow.lineCapStyle = kCGLineCapRound;
        [arrow stroke];
        UIBezierPath *head = [UIBezierPath bezierPath];
        [head moveToPoint:CGPointMake(9.0f, 12.0f)];
        [head addLineToPoint:CGPointMake(15.0f, 19.0f)];
        [head addLineToPoint:CGPointMake(21.0f, 12.0f)];
        [head closePath];
        [head fill];
        UIBezierPath *tray = [UIBezierPath bezierPath];
        [tray moveToPoint:CGPointMake(6.0f, 21.0f)];
        [tray addLineToPoint:CGPointMake(6.0f, 25.0f)];
        [tray addLineToPoint:CGPointMake(24.0f, 25.0f)];
        [tray addLineToPoint:CGPointMake(24.0f, 21.0f)];
        tray.lineWidth = 2.2f;
        tray.lineCapStyle = kCGLineCapRound;
        tray.lineJoinStyle = kCGLineJoinRound;
        [tray stroke];
    }) retain];
    return image;
}

static UIImage *ALTabIconBookmarks(void) {
    static UIImage *image;
    if (image) return image;
    image = [ALTabMask(^(CGContextRef ctx, CGRect rect) {
        (void)ctx; (void)rect;
        UIBezierPath *path = [UIBezierPath bezierPath];
        [path moveToPoint:CGPointMake(8.0f, 4.0f)];
        [path addLineToPoint:CGPointMake(22.0f, 4.0f)];
        [path addLineToPoint:CGPointMake(22.0f, 26.0f)];
        [path addLineToPoint:CGPointMake(15.0f, 20.0f)];
        [path addLineToPoint:CGPointMake(8.0f, 26.0f)];
        [path closePath];
        [path fill];
    }) retain];
    return image;
}

static UITabBarItem *ALMakeTabItem(NSString *title, UIImage *image, NSInteger tag) {
    UITabBarItem *item = [[[UITabBarItem alloc] initWithTitle:title
                                                        image:image
                                                          tag:tag] autorelease];
    item.title = title;
    /* selected title red (white disappears on light bar) */
    if ([item respondsToSelector:@selector(setTitleTextAttributes:forState:)]) {
        NSDictionary *selected = [NSDictionary dictionaryWithObjectsAndKeys:
                                  ALAccent(), UITextAttributeTextColor,
                                  [UIFont boldSystemFontOfSize:10.0f], UITextAttributeFont,
                                  nil];
        NSDictionary *normal = [NSDictionary dictionaryWithObjectsAndKeys:
                                ALMutedText(), UITextAttributeTextColor,
                                [UIFont systemFontOfSize:10.0f], UITextAttributeFont,
                                nil];
        [item setTitleTextAttributes:normal forState:UIControlStateNormal];
        [item setTitleTextAttributes:selected forState:UIControlStateSelected];
        [item setTitleTextAttributes:selected forState:UIControlStateHighlighted];
    }
    return item;
}

@interface AniLibertyAppDelegate : UIResponder <UIApplicationDelegate> {
    UIWindow *_window;
}
@property (nonatomic, retain) UIWindow *window;
- (void)themeDidChange:(NSNotification *)note;
@end

@implementation AniLibertyAppDelegate
@synthesize window = _window;

- (BOOL)application:(UIApplication *)application
didFinishLaunchingWithOptions:(NSDictionary *)launchOptions {
    (void)application; (void)launchOptions;
    self.window = [[[UIWindow alloc] initWithFrame:[[UIScreen mainScreen] bounds]] autorelease];
    self.window.backgroundColor = ALBackground();
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(themeDidChange:)
                                                 name:ALThemeDidChangeNotification
                                               object:nil];

    ALWatchingViewController *watching = [[[ALWatchingViewController alloc] init] autorelease];
    UINavigationController *watchingNav = [[[UINavigationController alloc]
        initWithRootViewController:watching] autorelease];
    ALStyleNavigationBar(watchingNav.navigationBar);
    watchingNav.tabBarItem = ALMakeTabItem(@"Смотрю", ALTabIconWatching(), 0);

    ALCatalogViewController *catalog = [[[ALCatalogViewController alloc] init] autorelease];
    UINavigationController *catalogNav = [[[UINavigationController alloc]
        initWithRootViewController:catalog] autorelease];
    ALStyleNavigationBar(catalogNav.navigationBar);
    catalogNav.tabBarItem = ALMakeTabItem(@"Избранное", ALTabIconFeatured(), 1);

    ALDownloadsViewController *downloads = [[[ALDownloadsViewController alloc] init] autorelease];
    UINavigationController *downloadsNav = [[[UINavigationController alloc]
        initWithRootViewController:downloads] autorelease];
    ALStyleNavigationBar(downloadsNav.navigationBar);
    downloadsNav.tabBarItem = ALMakeTabItem(@"Загрузки", ALTabIconDownloads(), 2);

    ALLibraryViewController *library = [[[ALLibraryViewController alloc] init] autorelease];
    UINavigationController *libraryNav = [[[UINavigationController alloc]
        initWithRootViewController:library] autorelease];
    ALStyleNavigationBar(libraryNav.navigationBar);
    libraryNav.tabBarItem = ALMakeTabItem(@"Закладки", ALTabIconBookmarks(), 3);

    UITabBarController *tabs = [[[UITabBarController alloc] init] autorelease];
    tabs.viewControllers = [NSArray arrayWithObjects:catalogNav, watchingNav, downloadsNav,
                            libraryNav, nil];
    catalogNav.tabBarItem.title = @"Избранное";
    watchingNav.tabBarItem.title = @"Смотрю";
    downloadsNav.tabBarItem.title = @"Загрузки";
    libraryNav.tabBarItem.title = @"Закладки";
    tabs.selectedIndex = 0;
    ALStyleTabBar(tabs.tabBar);
    self.window.rootViewController = tabs;
    [self.window makeKeyAndVisible];
    return YES;
}

- (void)themeDidChange:(NSNotification *)note {
    (void)note;
    ALApplyThemeToWindow(self.window);
}

#if __IPHONE_OS_VERSION_MAX_ALLOWED >= 70000
- (UIInterfaceOrientationMask)application:(UIApplication *)application
#else
- (NSUInteger)application:(UIApplication *)application
#endif
 supportedInterfaceOrientationsForWindow:(UIWindow *)window {
    (void)application; (void)window;
    return UIInterfaceOrientationMaskAllButUpsideDown;
}

- (BOOL)application:(UIApplication *)application
 shouldSaveApplicationState:(NSCoder *)coder {
    (void)application; (void)coder;
    return NO;
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
    [_window release];
    [super dealloc];
}

@end

/* write senkotlsfix prefs (xml) so old ios can hit modern tls */
static void ALEnableTLSFixForBundle(void) {
    NSString *path = @"/var/mobile/Library/Preferences/com.senko.senkotlsfix.plist";
    NSMutableDictionary *prefs = [NSMutableDictionary dictionaryWithContentsOfFile:path];
    if (!prefs) prefs = [NSMutableDictionary dictionary];
    /* current + old bundle id */
    [prefs setObject:[NSNumber numberWithBool:YES] forKey:@"enabled-com.sqmrak.aniliberty"];
    [prefs setObject:[NSNumber numberWithBool:YES] forKey:@"enabled-com.sqmrak.anilibria"];
    if (![prefs objectForKey:@"tls13"])
        [prefs setObject:[NSNumber numberWithBool:YES] forKey:@"tls13"];
    if (![prefs objectForKey:@"drainGuard"])
        [prefs setObject:[NSNumber numberWithBool:YES] forKey:@"drainGuard"];
    if (![prefs objectForKey:@"systemFallback"])
        [prefs setObject:[NSNumber numberWithBool:YES] forKey:@"systemFallback"];
    NSData *xml = [NSPropertyListSerialization dataWithPropertyList:prefs
                                                             format:NSPropertyListXMLFormat_v1_0
                                                            options:0
                                                              error:NULL];
    if (xml.length) [xml writeToFile:path atomically:YES];

    CFPreferencesSetAppValue(CFSTR("enabled-com.sqmrak.aniliberty"),
                             kCFBooleanTrue, CFSTR("com.senko.senkotlsfix"));
    CFPreferencesSetAppValue(CFSTR("enabled-com.sqmrak.anilibria"),
                             kCFBooleanTrue, CFSTR("com.senko.senkotlsfix"));
    CFPreferencesAppSynchronize(CFSTR("com.senko.senkotlsfix"));
}

static void ALInstallTLSFix(void) {
    ALEnableTLSFixForBundle();
    /* substrate usually injects this; dlopen as backup */
    if (access("/usr/lib/senkotlsfix.dylib", F_OK) == 0)
        (void)dlopen("/usr/lib/senkotlsfix.dylib", RTLD_NOW | RTLD_GLOBAL);
    else if (access("/Library/MobileSubstrate/DynamicLibraries/senkotlsfix.dylib", F_OK) == 0)
        (void)dlopen("/Library/MobileSubstrate/DynamicLibraries/senkotlsfix.dylib",
                     RTLD_NOW | RTLD_GLOBAL);
}

int main(int argc, char **argv) {
    NSAutoreleasePool *pool = [[NSAutoreleasePool alloc] init];
    ALInstallTLSFix();
    int result = UIApplicationMain(argc, argv, nil, @"AniLibertyAppDelegate");
    [pool release];
    return result;
}
