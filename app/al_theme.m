#import "al_theme.h"
#import "app_common.h"
#include <math.h>

static UIColor *ALCellBorderColor(void) {
    return ALDarkTheme()
        ? [UIColor colorWithWhite:1.0f alpha:0.42f]
        : ALSeparatorColor();
}

@interface ALThemeGradientView : UIView {
    BOOL _cell;
    BOOL _selected;
    CAGradientLayer *_gradient;
}
- (id)initWithCell:(BOOL)cell selected:(BOOL)selected;
- (void)refreshTheme;
@end

@implementation ALThemeCell

- (void)layoutSubviews {
    [super layoutSubviews];
    CGRect frame = self.bounds;
    self.backgroundView.frame = frame;
    self.selectedBackgroundView.frame = frame;
    if (self.imageView.image) {
        UIImageView *poster = self.imageView;
        poster.contentMode = UIViewContentModeScaleAspectFill;
        poster.clipsToBounds = YES;
        poster.layer.cornerRadius = 7.0f;
        poster.layer.borderWidth = 1.0f;
        poster.layer.borderColor = ALAccent().CGColor;
        CGRect posterFrame = poster.frame;
        posterFrame.size = CGSizeMake(64.0f, 64.0f);
        posterFrame.origin.y = floorf((self.contentView.bounds.size.height - 64.0f) / 2.0f);
        poster.frame = posterFrame;
    }
}

@end

@implementation ALThemeGradientView

- (id)initWithCell:(BOOL)cell selected:(BOOL)selected {
    self = [super initWithFrame:CGRectZero];
    if (self) {
        _cell = cell;
        _selected = selected;
        self.opaque = YES;
        self.clipsToBounds = YES;
        _gradient = [[CAGradientLayer alloc] init];
        [self.layer addSublayer:_gradient];
        [self refreshTheme];
    }
    return self;
}

- (void)refreshTheme {
    if (_cell) {
        self.backgroundColor = _selected
            ? (ALDarkTheme() ? ALColor(0.28f, 0.12f, 0.13f, 1.0f) : ALColor(1.0f, 0.92f, 0.92f, 1.0f))
            : ALSurface();
        self.layer.cornerRadius = 9.0f;
        self.layer.borderWidth = 1.0f;
        self.layer.borderColor = ALCellBorderColor().CGColor;
    } else {
        self.backgroundColor = ALBackground();
    }
    [self setNeedsLayout];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    _gradient.frame = self.bounds;
    if (_cell) {
        self.layer.borderWidth = 1.0f;
        self.layer.borderColor = ALCellBorderColor().CGColor;
    }
    UIColor *top;
    UIColor *bottom;
    if (_cell) {
        if (ALDarkTheme()) {
            top = _selected ? ALColor(0.31f, 0.12f, 0.14f, 1.0f) : ALSurface();
            bottom = top;
        } else {
            top = _selected ? ALColor(1.0f, 0.95f, 0.95f, 1.0f) : [UIColor whiteColor];
            bottom = _selected ? ALColor(1.0f, 0.88f, 0.88f, 1.0f) : ALColor(0.985f, 0.985f, 0.985f, 1.0f);
        }
    } else {
        if (ALDarkTheme()) {
            top = ALBackground();
            bottom = top;
        } else {
            top = ALColor(0.98f, 0.98f, 0.98f, 1.0f);
            bottom = ALBackground();
        }
    }
    _gradient.colors = [NSArray arrayWithObjects:
                        (id)top.CGColor, (id)bottom.CGColor, nil];
    _gradient.locations = [NSArray arrayWithObjects:
                           [NSNumber numberWithFloat:0.0f],
                           [NSNumber numberWithFloat:1.0f], nil];
}

- (void)dealloc {
    [_gradient release];
    [super dealloc];
}

@end

UIView *ALTableBackground(void) {
    return [[[ALThemeGradientView alloc] initWithCell:NO selected:NO] autorelease];
}

UIView *ALCellBackground(BOOL selected) {
    return [[[ALThemeGradientView alloc] initWithCell:YES selected:selected] autorelease];
}

UIImage *ALTabBarBackgroundImage(void) {
    static UIImage *lightImage;
    static UIImage *darkImage;
    UIImage **slot = ALDarkTheme() ? &darkImage : &lightImage;
    if (*slot) return *slot;
    CGSize size = CGSizeMake(1.0f, 49.0f);
    UIGraphicsBeginImageContextWithOptions(size, YES, 0.0f);
    CGColorSpaceRef space = CGColorSpaceCreateDeviceRGB();
    UIColor *top = ALDarkTheme() ? ALColor(0.16f, 0.16f, 0.17f, 1.0f)
                                 : ALColor(1.0f, 1.0f, 1.0f, 1.0f);
    UIColor *bottom = ALDarkTheme() ? ALColor(0.11f, 0.11f, 0.12f, 1.0f)
                                    : ALColor(0.93f, 0.93f, 0.94f, 1.0f);
    NSArray *colors = [NSArray arrayWithObjects:
                       (id)top.CGColor, (id)bottom.CGColor, nil];
    CGFloat locations[] = {0.0f, 1.0f};
    CGGradientRef gradient = CGGradientCreateWithColors(space,
                                                         (CFArrayRef)colors,
                                                         locations);
    CGContextRef context = UIGraphicsGetCurrentContext();
    CGContextDrawLinearGradient(context, gradient, CGPointMake(0, 0),
                                CGPointMake(0, size.height), 0);
    CGGradientRelease(gradient);
    CGColorSpaceRelease(space);
    *slot = [UIGraphicsGetImageFromCurrentImageContext() retain];
    UIGraphicsEndImageContext();
    return *slot;
}

UIImage *ALTabSelectionIndicatorImage(void) {
    /* transparent indicator; selection = red title/icon only */
    CGSize size = CGSizeMake(1.0f, 1.0f);
    UIGraphicsBeginImageContextWithOptions(size, NO, 0.0f);
    CGContextClearRect(UIGraphicsGetCurrentContext(), CGRectMake(0, 0, 1, 1));
    UIImage *indicator = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return indicator;
}

UIImage *ALRedDisclosureImage(void) {
    static UIImage *image;
    if (image) return image;
    CGSize size = CGSizeMake(10.0f, 16.0f);
    UIGraphicsBeginImageContextWithOptions(size, NO, 0.0f);
    UIBezierPath *path = [UIBezierPath bezierPath];
    [path moveToPoint:CGPointMake(2.0f, 2.0f)];
    [path addLineToPoint:CGPointMake(8.0f, 8.0f)];
    [path addLineToPoint:CGPointMake(2.0f, 14.0f)];
    path.lineWidth = 2.2f;
    path.lineCapStyle = kCGLineCapRound;
    path.lineJoinStyle = kCGLineJoinRound;
    [ALAccent() setStroke];
    [path stroke];
    image = [UIGraphicsGetImageFromCurrentImageContext() retain];
    UIGraphicsEndImageContext();
    return image;
}

UIView *ALRedDisclosureAccessory(void) {
    UIImageView *view = [[[UIImageView alloc] initWithImage:ALRedDisclosureImage()] autorelease];
    view.contentMode = UIViewContentModeCenter;
    view.frame = CGRectMake(0, 0, 14.0f, 18.0f);
    return view;
}

void ALStyleTabBar(UITabBar *tabBar) {
    if (!tabBar) return;
    tabBar.backgroundImage = ALTabBarBackgroundImage();
    tabBar.tintColor = ALAccent();
    if ([tabBar respondsToSelector:@selector(setSelectedImageTintColor:)])
        tabBar.selectedImageTintColor = ALAccent();
    if ([tabBar respondsToSelector:@selector(setUnselectedItemTintColor:)])
        [tabBar performSelector:@selector(setUnselectedItemTintColor:)
                     withObject:ALMutedText()];
    if ([tabBar respondsToSelector:@selector(setSelectionIndicatorImage:)])
        tabBar.selectionIndicatorImage = ALTabSelectionIndicatorImage();
    if ([tabBar respondsToSelector:@selector(setBarTintColor:)])
        [tabBar performSelector:@selector(setBarTintColor:) withObject:ALSurface()];
    for (UITabBarItem *item in tabBar.items) {
        if (![item respondsToSelector:@selector(setTitleTextAttributes:forState:)]) continue;
        NSDictionary *selected = [NSDictionary dictionaryWithObjectsAndKeys:
                                  ALAccent(), UITextAttributeTextColor, nil];
        NSDictionary *normal = [NSDictionary dictionaryWithObjectsAndKeys:
                                ALMutedText(), UITextAttributeTextColor, nil];
        [item setTitleTextAttributes:normal forState:UIControlStateNormal];
        [item setTitleTextAttributes:selected forState:UIControlStateSelected];
    }
}

void ALStyleSearchBar(UISearchBar *searchBar) {
    if (!searchBar) return;
    searchBar.barStyle = ALDarkTheme() ? UIBarStyleBlack : UIBarStyleDefault;
    searchBar.tintColor = ALAccent();
    searchBar.translucent = NO;
    if ([searchBar respondsToSelector:@selector(setBackgroundImage:)]) {
        CGSize size = CGSizeMake(1.0f, 44.0f);
        UIGraphicsBeginImageContextWithOptions(size, YES, 0.0f);
        UIColor *bg = ALDarkTheme() ? ALColor(0.12f, 0.12f, 0.13f, 1.0f)
                                    : ALColor(0.94f, 0.94f, 0.95f, 1.0f);
        [bg setFill];
        UIRectFill(CGRectMake(0, 0, size.width, size.height));
        UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
        UIGraphicsEndImageContext();
        [searchBar setBackgroundImage:img];
    }
    for (UIView *sub in searchBar.subviews) {
        for (UIView *child in sub.subviews) {
            if ([child isKindOfClass:[UITextField class]]) {
                UITextField *field = (UITextField *)child;
                field.textColor = ALText();
                field.backgroundColor = ALDarkTheme()
                    ? ALColor(0.18f, 0.18f, 0.20f, 1.0f)
                    : ALColor(1.0f, 1.0f, 1.0f, 1.0f);
                field.borderStyle = UITextBorderStyleRoundedRect;
            }
        }
    }
    searchBar.backgroundColor = ALDarkTheme()
        ? ALColor(0.12f, 0.12f, 0.13f, 1.0f)
        : [UIColor clearColor];
}

static void ALApplyThemeToViewController(UIViewController *controller) {
    if (!controller) return;
    if (controller.view) {
        controller.view.backgroundColor = ALBackground();
        if ([controller isKindOfClass:[UITableViewController class]]) {
            UITableView *table = [(UITableViewController *)controller tableView];
            ALStyleTableView(table);
            table.backgroundView = ALTableBackground();
            [table reloadData];
        }
    }
    if (controller.navigationController)
        ALStyleNavigationBar(controller.navigationController.navigationBar);
    for (UIViewController *child in controller.childViewControllers)
        ALApplyThemeToViewController(child);
    if ([controller isKindOfClass:[UINavigationController class]]) {
        UINavigationController *nav = (UINavigationController *)controller;
        ALStyleNavigationBar(nav.navigationBar);
        for (UIViewController *child in nav.viewControllers)
            ALApplyThemeToViewController(child);
    }
    if ([controller isKindOfClass:[UITabBarController class]]) {
        UITabBarController *tabs = (UITabBarController *)controller;
        ALStyleTabBar(tabs.tabBar);
        for (UIViewController *child in tabs.viewControllers)
            ALApplyThemeToViewController(child);
    }
}

void ALApplyThemeToWindow(UIWindow *window) {
    if (!window) return;
    window.backgroundColor = ALBackground();
    ALApplyThemeToViewController(window.rootViewController);
}
