#import <UIKit/UIKit.h>

@class ALAPI;

@interface ALTitleViewController : UITableViewController <UIActionSheetDelegate> {
    NSDictionary *_titleData;
    NSMutableArray *_episodes;
    NSMutableArray *_torrents;
    ALAPI *_api;
    NSMutableArray *_starButtons;
    UIButton *_libraryButton;
    UILabel *_libraryStatusLabel;
    UIView *_titleHeader;
    CGFloat _lastHeaderWidth;
    BOOL _didAutoResume;
    BOOL _layoutBusy;
}
- (id)initWithTitle:(NSDictionary *)title;
@end
