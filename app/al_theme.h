#ifndef ANILIBRIA_AL_THEME_H
#define ANILIBRIA_AL_THEME_H

#import <UIKit/UIKit.h>

@interface ALThemeCell : UITableViewCell
@end

UIView *ALTableBackground(void);
UIView *ALCellBackground(BOOL selected);
UIImage *ALTabBarBackgroundImage(void);
UIImage *ALTabSelectionIndicatorImage(void);
UIImage *ALRedDisclosureImage(void);
UIView *ALRedDisclosureAccessory(void);
void ALStyleTabBar(UITabBar *tabBar);
void ALApplyThemeToWindow(UIWindow *window);
void ALStyleSearchBar(UISearchBar *searchBar);

#endif
