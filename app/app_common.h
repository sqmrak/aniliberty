#ifndef ANILIBRIA_APP_COMMON_H
#define ANILIBRIA_APP_COMMON_H

#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>

static inline UIColor *ALColor(CGFloat r, CGFloat g, CGFloat b, CGFloat a) {
    return [UIColor colorWithRed:r green:g blue:b alpha:a];
}

static inline BOOL ALIsPad(void) {
    return [[UIDevice currentDevice] userInterfaceIdiom] == UIUserInterfaceIdiomPad;
}

#define ALThemeDarkKey @"ALDarkTheme"
#define ALThemeDidChangeNotification @"ALThemeDidChangeNotification"
#define ALPlayerShowOpeningKey @"ALPlayerShowOpeningButton"
#define ALPlayerShowEndingKey @"ALPlayerShowEndingButton"
#define ALPlayerAutoplayTitleKey @"ALPlayerAutoplayFromTitle"

static inline BOOL ALDarkTheme(void) {
    return [[NSUserDefaults standardUserDefaults] boolForKey:ALThemeDarkKey];
}

static inline void ALSetDarkTheme(BOOL dark) {
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    [defaults setBool:dark forKey:ALThemeDarkKey];
    [defaults synchronize];
    [[NSNotificationCenter defaultCenter]
     postNotificationName:ALThemeDidChangeNotification object:nil];
}

/* player preferences default to current behavior */
static inline BOOL ALPlayerShowOpeningButton(void) {
    id value = [[NSUserDefaults standardUserDefaults] objectForKey:ALPlayerShowOpeningKey];
    return !value || [value boolValue];
}

static inline BOOL ALPlayerShowEndingButton(void) {
    id value = [[NSUserDefaults standardUserDefaults] objectForKey:ALPlayerShowEndingKey];
    return !value || [value boolValue];
}

static inline BOOL ALPlayerAutoplayFromTitle(void) {
    id value = [[NSUserDefaults standardUserDefaults] objectForKey:ALPlayerAutoplayTitleKey];
    return !value || [value boolValue];
}

static inline void ALSetPlayerPreference(NSString *key, BOOL value) {
    if (!key.length) return;
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    [defaults setBool:value forKey:key];
    [defaults synchronize];
}

static inline UIColor *ALBackground(void) {
    if (ALDarkTheme()) return ALColor(0.10f, 0.10f, 0.11f, 1.0f);
    return ALColor(0.97f, 0.97f, 0.97f, 1.0f);
}
static inline UIColor *ALSurface(void) {
    if (ALDarkTheme()) return ALColor(0.15f, 0.15f, 0.17f, 1.0f);
    return [UIColor whiteColor];
}
static inline UIColor *ALSurfaceTop(void) {
    if (ALDarkTheme()) return ALColor(0.55f, 0.05f, 0.07f, 1.0f);
    return ALColor(0.78f, 0.08f, 0.10f, 1.0f);
}
static inline UIColor *ALAccent(void) { return ALColor(0.86f, 0.10f, 0.13f, 1.0f); }
static inline UIColor *ALText(void) {
    if (ALDarkTheme()) return ALColor(0.94f, 0.94f, 0.95f, 1.0f);
    return ALColor(0.10f, 0.10f, 0.11f, 1.0f);
}
static inline UIColor *ALMutedText(void) {
    if (ALDarkTheme()) return ALColor(0.62f, 0.62f, 0.66f, 1.0f);
    return ALColor(0.48f, 0.48f, 0.50f, 1.0f);
}
static inline UIColor *ALSeparatorColor(void) {
    if (ALDarkTheme()) return ALColor(0.28f, 0.28f, 0.30f, 1.0f);
    return ALColor(0.86f, 0.86f, 0.87f, 1.0f);
}
static inline UIColor *ALChipBorder(void) {
    if (ALDarkTheme()) return ALColor(0.35f, 0.35f, 0.38f, 1.0f);
    return ALColor(0.86f, 0.86f, 0.87f, 1.0f);
}

static inline UIImage *ALNavigationBarImage(void);

static inline void ALStyleNavigationBar(UINavigationBar *bar) {
    if (!bar) return;
    bar.barStyle = ALDarkTheme() ? UIBarStyleBlack : UIBarStyleDefault;
    bar.translucent = NO;
    /* tint = back/bar buttons; title is white via titleTextAttributes */
    bar.tintColor = ALAccent();
    if ([bar respondsToSelector:@selector(setBarTintColor:)])
        [bar performSelector:@selector(setBarTintColor:) withObject:ALSurfaceTop()];
    if ([bar respondsToSelector:@selector(setBackgroundImage:forBarMetrics:)])
        [bar setBackgroundImage:ALNavigationBarImage() forBarMetrics:UIBarMetricsDefault];
    if ([bar respondsToSelector:@selector(setTitleTextAttributes:)])
        bar.titleTextAttributes = [NSDictionary dictionaryWithObject:[UIColor whiteColor]
                                                                 forKey:UITextAttributeTextColor];
}

static inline void ALStyleTableView(UITableView *tableView) {
    if (!tableView) return;
    tableView.backgroundColor = ALBackground();
    tableView.separatorColor = ALDarkTheme() ? ALSeparatorColor() : ALAccent();
}

static inline UIImage *ALNavigationBarImage(void) {
    static UIImage *lightImage;
    static UIImage *darkImage;
    UIImage **slot = ALDarkTheme() ? &darkImage : &lightImage;
    if (*slot) return *slot;
    CGSize size = CGSizeMake(1.0f, 44.0f);
    UIGraphicsBeginImageContextWithOptions(size, YES, 0.0f);
    CGColorSpaceRef space = CGColorSpaceCreateDeviceRGB();
    CGFloat topR = ALDarkTheme() ? 0.72f : 0.98f;
    CGFloat botR = ALDarkTheme() ? 0.42f : 0.70f;
    NSArray *colors = [NSArray arrayWithObjects:
                       (id)ALColor(topR, 0.12f, 0.14f, 1.0f).CGColor,
                       (id)ALColor(botR, 0.03f, 0.05f, 1.0f).CGColor, nil];
    CGFloat locations[] = {0.0f, 1.0f};
    CGGradientRef gradient = CGGradientCreateWithColors(space,
                                                         (CFArrayRef)colors,
                                                         locations);
    CGContextDrawLinearGradient(UIGraphicsGetCurrentContext(), gradient,
                                CGPointMake(0, 0), CGPointMake(0, size.height), 0);
    CGGradientRelease(gradient);
    CGColorSpaceRelease(space);
    *slot = [UIGraphicsGetImageFromCurrentImageContext() retain];
    UIGraphicsEndImageContext();
    return *slot;
}

static inline UIImage *ALButtonImage(BOOL pressed) {
    CGFloat top = pressed ? 0.98f : 0.90f;
    CGFloat bottom = pressed ? 0.55f : 0.34f;
    CGSize size = CGSizeMake(72.0f, 44.0f);
    UIGraphicsBeginImageContextWithOptions(size, NO, 0.0f);
    CGContextRef context = UIGraphicsGetCurrentContext();
    CGContextSaveGState(context);
    CGRect rect = CGRectInset(CGRectMake(0, 0, size.width, size.height), 1, 1);
    UIBezierPath *path = [UIBezierPath bezierPathWithRoundedRect:rect cornerRadius:7];
    [path addClip];
    NSArray *colors = [NSArray arrayWithObjects:
                       (id)ALColor(top, 0.18f, 0.20f, 1).CGColor,
                       (id)ALColor(bottom, 0.035f, 0.045f, 1).CGColor, nil];
    CGFloat locations[] = {0.0f, 1.0f};
    CGColorSpaceRef space = CGColorSpaceCreateDeviceRGB();
    CGGradientRef gradient = CGGradientCreateWithColors(space, (CFArrayRef)colors, locations);
    CGContextDrawLinearGradient(context, gradient, CGPointMake(0, 0),
                                CGPointMake(0, size.height), 0);
    CGGradientRelease(gradient);
    CGColorSpaceRelease(space);
    CGContextRestoreGState(context);
    [ALColor(0.70f, 0.02f, 0.05f, 0.65f) setStroke];
    path.lineWidth = 1;
    [path stroke];
    UIImage *image = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return [image stretchableImageWithLeftCapWidth:14 topCapHeight:14];
}

static inline UIButton *ALButton(NSString *title) {
    UIButton *button = [UIButton buttonWithType:UIButtonTypeCustom];
    [button setTitle:title forState:UIControlStateNormal];
    [button setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    button.titleLabel.font = [UIFont boldSystemFontOfSize:14];
    [button setBackgroundImage:ALButtonImage(NO) forState:UIControlStateNormal];
    [button setBackgroundImage:ALButtonImage(YES) forState:UIControlStateHighlighted];
    return button;
}

static inline UIBarButtonItem *ALRedBarButtonItem(NSString *title, id target, SEL action,
                                                   CGFloat width) {
    UIButton *button = ALButton(title);
    button.frame = CGRectMake(0, 0, width, 32.0f);
    button.titleLabel.font = [UIFont boldSystemFontOfSize:13.0f];
    [button addTarget:target action:action forControlEvents:UIControlEventTouchUpInside];
    return [[[UIBarButtonItem alloc] initWithCustomView:button] autorelease];
}

static inline UIImage *ALPlaceholderImage(void) {
    static UIImage *image;
    if (image) return image;
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(64, 64), YES, 0);
    [ALColor(0.93f, 0.93f, 0.93f, 1.0f) setFill];
    UIRectFill(CGRectMake(0, 0, 64, 64));
    [ALAccent() setFill];
    UIRectFill(CGRectMake(0, 56, 64, 8));
    image = [UIGraphicsGetImageFromCurrentImageContext() retain];
    UIGraphicsEndImageContext();
    return image;
}

static inline NSString *ALString(id value) {
    if ([value isKindOfClass:[NSString class]]) return value;
    if ([value respondsToSelector:@selector(stringValue)]) return [value stringValue];
    return @"";
}

static inline NSString *ALLink(id value) {
    if ([value isKindOfClass:[NSDictionary class]]) {
        NSString *url = ALString([value objectForKey:@"url"]);
        if (!url.length) url = ALString([value objectForKey:@"src"]);
        if (!url.length) url = ALString([value objectForKey:@"href"]);
        return url;
    }
    return ALString(value);
}

static inline NSString *ALTitleName(NSDictionary *title) {
    NSDictionary *name = [title objectForKey:@"name"];
    if ([name isKindOfClass:[NSDictionary class]]) {
        NSString *main = ALString([name objectForKey:@"main"]);
        if (main.length) return main;
        NSString *english = ALString([name objectForKey:@"english"]);
        if (english.length) return english;
    }
    NSDictionary *names = [title objectForKey:@"names"];
    NSString *value = [names isKindOfClass:[NSDictionary class]]
        ? ALString([names objectForKey:@"ru"]) : @"";
    if (!value.length && [names isKindOfClass:[NSDictionary class]])
        value = ALString([names objectForKey:@"en"]);
    if (!value.length) value = ALString([title objectForKey:@"name"]);
    return value.length ? value : @"untitled";
}

static inline NSString *ALTitleCode(NSDictionary *title) {
    /* prefer alias/slug over numeric id */
    NSString *code = ALString([title objectForKey:@"code"]);
    if (!code.length) code = ALString([title objectForKey:@"alias"]);
    if (!code.length) code = ALString([title objectForKey:@"id"]);
    return code;
}

static inline NSString *ALPosterURL(NSDictionary *title) {
    NSDictionary *poster = [title objectForKey:@"poster"];
    if ([poster isKindOfClass:[NSDictionary class]]) {
        NSString *url = ALString([poster objectForKey:@"src"]);
        if (!url.length) url = ALString([poster objectForKey:@"preview"]);
        if (!url.length) url = ALString([poster objectForKey:@"thumbnail"]);
        NSDictionary *optimized = [poster objectForKey:@"optimized"];
        if (!url.length && [optimized isKindOfClass:[NSDictionary class]])
            url = ALString([optimized objectForKey:@"src"]);
        if (url.length) return url;
    }
    NSDictionary *posters = [title objectForKey:@"posters"];
    NSDictionary *medium = [posters isKindOfClass:[NSDictionary class]]
        ? [posters objectForKey:@"medium"] : nil;
    NSString *url = [medium isKindOfClass:[NSDictionary class]]
        ? ALString([medium objectForKey:@"url"]) : @"";
    if (!url.length) url = ALString([medium objectForKey:@"src"]);
    if (!url.length) url = ALString([title objectForKey:@"poster"]);
    return url;
}

static inline NSString *ALAbsoluteURL(NSString *url) {
    if (!url.length) return @"";
    if ([url hasPrefix:@"//"]) return [@"https:" stringByAppendingString:url];
    if ([url hasPrefix:@"/"]) return [@"https://aniliberty.top" stringByAppendingString:url];
    return url;
}

static inline void ALLoadImage(NSString *url, UIImageView *imageView) {
    if (!url.length) return;
    NSURLRequest *request = [NSURLRequest requestWithURL:[NSURL URLWithString:ALAbsoluteURL(url)]
                                             cachePolicy:NSURLRequestUseProtocolCachePolicy
                                         timeoutInterval:20.0];
    __block UIImageView *target = [imageView retain];
    [NSURLConnection sendAsynchronousRequest:request
                                       queue:[NSOperationQueue mainQueue]
                           completionHandler:^(NSURLResponse *response, NSData *data, NSError *error) {
        (void)response;
        if (!error && data.length) target.image = [UIImage imageWithData:data];
        [target release];
    }];
}

static inline void ALLoadImageInCell(NSString *url, UITableViewCell *cell) {
    if (!url.length || !cell) return;
    NSURLRequest *request = [NSURLRequest requestWithURL:[NSURL URLWithString:ALAbsoluteURL(url)]
                                             cachePolicy:NSURLRequestUseProtocolCachePolicy
                                         timeoutInterval:20.0];
    __block UITableViewCell *target = [cell retain];
    NSInteger expectedTag = cell.tag;
    [NSURLConnection sendAsynchronousRequest:request
                                       queue:[NSOperationQueue mainQueue]
                           completionHandler:^(NSURLResponse *response, NSData *data, NSError *error) {
        (void)response;
        if (!error && data.length && target.tag == expectedTag) {
            UIImage *image = [UIImage imageWithData:data];
            if (image) {
                target.imageView.image = image;
                [target setNeedsLayout];
            }
        }
        [target release];
    }];
}

#endif
