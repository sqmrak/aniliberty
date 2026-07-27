#import <UIKit/UIKit.h>

@class ALAPI;

@interface ALCatalogViewController : UITableViewController <UISearchBarDelegate> {
    ALAPI *_api;
    NSMutableArray *_titles;
    NSMutableArray *_genres;
    UIView *_homeHeader;
    UISearchBar *_searchBar;
    UIScrollView *_genresScroll;
    UILabel *_expectedLabel;
    UIScrollView *_featuredScroll;
    UILabel *_statusLabel;
    UILabel *_sectionTitleLabel;
    NSInteger _selectedGenreId;
    NSString *_selectedGenreName;
    CGFloat _lastHeaderWidth;
    NSUInteger _requestGeneration;
}
@end
