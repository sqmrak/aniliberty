#import "library_vc.h"
#import "app_common.h"
#import "al_theme.h"
#import "al_library.h"
#import "title_vc.h"

@interface ALLibraryCell : UITableViewCell {
    UIImageView *_poster;
    UILabel *_title;
    UILabel *_meta;
    NSString *_posterURL;
}
- (void)setEntry:(NSDictionary *)entry;
@end

@implementation ALLibraryCell

- (id)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)reuseIdentifier {
    self = [super initWithStyle:style reuseIdentifier:reuseIdentifier];
    if (self) {
        self.backgroundColor = [UIColor clearColor];
        self.contentView.backgroundColor = [UIColor clearColor];
        self.selectionStyle = UITableViewCellSelectionStyleGray;
        self.backgroundView = ALCellBackground(NO);
        self.selectedBackgroundView = ALCellBackground(YES);
        _poster = [[UIImageView alloc] initWithImage:ALPlaceholderImage()];
        _poster.contentMode = UIViewContentModeScaleAspectFill;
        _poster.clipsToBounds = YES;
        _poster.layer.cornerRadius = 7.0f;
        _poster.layer.borderWidth = 1.0f;
        _poster.layer.borderColor = ALAccent().CGColor;
        [self.contentView addSubview:_poster];
        _title = [[UILabel alloc] initWithFrame:CGRectZero];
        _title.backgroundColor = [UIColor clearColor];
        _title.textColor = ALText();
        _title.font = [UIFont boldSystemFontOfSize:16.0f];
        _title.numberOfLines = 2;
        [self.contentView addSubview:_title];
        _meta = [[UILabel alloc] initWithFrame:CGRectZero];
        _meta.backgroundColor = [UIColor clearColor];
        _meta.textColor = ALAccent();
        _meta.font = [UIFont systemFontOfSize:12.0f];
        [self.contentView addSubview:_meta];
    }
    return self;
}

- (void)prepareForReuse {
    [super prepareForReuse];
    [_posterURL release];
    _posterURL = nil;
    _poster.image = ALPlaceholderImage();
    _title.text = nil;
    _meta.text = nil;
}

- (void)setEntry:(NSDictionary *)entry {
    NSString *url = ALPosterURL(entry);
    [_posterURL release];
    _posterURL = [url copy];
    _poster.image = ALPlaceholderImage();
    _title.text = ALString([entry objectForKey:@"title"]);
    if (!_title.text.length) _title.text = ALTitleName(entry);
    NSInteger rating = [[entry objectForKey:@"rating"] integerValue];
    NSString *year = ALString([entry objectForKey:@"year"]);
    _meta.text = rating > 0
        ? [NSString stringWithFormat:@"%@  %@/5", year, [@"★★★★★" substringToIndex:rating]]
        : year;
    if (!url.length) return;
    NSURLRequest *request = [NSURLRequest requestWithURL:[NSURL URLWithString:ALAbsoluteURL(url)]
                                             cachePolicy:NSURLRequestUseProtocolCachePolicy
                                         timeoutInterval:20.0];
    ALLibraryCell *target = [self retain];
    [NSURLConnection sendAsynchronousRequest:request queue:[NSOperationQueue mainQueue]
                           completionHandler:^(NSURLResponse *response, NSData *data, NSError *error) {
        (void)response;
        if (!error && data.length && [target->_posterURL isEqualToString:url]) {
            UIImage *image = [UIImage imageWithData:data];
            if (image) target->_poster.image = image;
        }
        [target release];
    }];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    _title.textColor = ALText();
    _meta.textColor = ALAccent();
    _poster.layer.borderColor = ALAccent().CGColor;
    CGRect bounds = self.contentView.bounds;
    CGFloat side = MIN(72.0f, MAX(64.0f, bounds.size.height - 16.0f));
    CGFloat top = floorf((bounds.size.height - side) / 2.0f);
    _poster.frame = CGRectMake(12, top, side, side);
    CGFloat x = 12 + side + 13;
    _title.frame = CGRectMake(x, top + 2, MAX(80.0f, bounds.size.width - x - 16), 40);
    _meta.frame = CGRectMake(x, top + 46, MAX(80.0f, bounds.size.width - x - 16), 18);
}

- (void)dealloc {
    [_poster release];
    [_title release];
    [_meta release];
    [_posterURL release];
    [super dealloc];
}

@end

@interface ALLibraryViewController ()
- (void)reloadLibrary;
- (ALLibraryStatus)statusForSection:(NSInteger)section;
@end

@implementation ALLibraryViewController

- (id)init {
    return [super initWithStyle:UITableViewStyleGrouped];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Моя библиотека";
    self.view.backgroundColor = ALBackground();
    self.tableView.backgroundColor = ALBackground();
    self.tableView.backgroundView = ALTableBackground();
    self.tableView.separatorStyle = UITableViewCellSeparatorStyleNone;
    self.navigationItem.rightBarButtonItem = ALRedBarButtonItem(@"Обновить", self,
                                                                  @selector(reloadLibrary), 76.0f);
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    self.view.backgroundColor = ALBackground();
    ALStyleTableView(self.tableView);
    self.tableView.backgroundView = ALTableBackground();
    if (self.navigationController) ALStyleNavigationBar(self.navigationController.navigationBar);
    [self reloadLibrary];
}

- (void)reloadLibrary {
    [self.tableView reloadData];
}

- (ALLibraryStatus)statusForSection:(NSInteger)section {
    if (section == 0) return ALLibraryStatusWatching;
    if (section == 1) return ALLibraryStatusWatchLater;
    return ALLibraryStatusWatched;
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    (void)tableView;
    return 3;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    (void)tableView;
    ALLibraryStatus status = [self statusForSection:section];
    return [[ALLibraryStore entriesForStatus:status] count];
}

- (UIView *)tableView:(UITableView *)tableView viewForHeaderInSection:(NSInteger)section {
    (void)tableView;
    UIView *header = [[[UIView alloc] initWithFrame:CGRectMake(0, 0,
                                                                 self.view.bounds.size.width, 34)] autorelease];
    header.backgroundColor = [UIColor clearColor];
    UILabel *label = [[[UILabel alloc] initWithFrame:CGRectMake(16, 7,
                                                                  self.view.bounds.size.width - 32, 22)] autorelease];
    label.text = section == 0 ? @"Смотрю" :
                 (section == 1 ? @"Планирую смотреть" : @"Просмотрено");
    label.textColor = ALAccent();
    label.font = [UIFont boldSystemFontOfSize:14.0f];
    label.backgroundColor = [UIColor clearColor];
    [header addSubview:label];
    return header;
}

- (CGFloat)tableView:(UITableView *)tableView heightForHeaderInSection:(NSInteger)section {
    (void)tableView; (void)section;
    return 34.0f;
}

- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath {
    (void)tableView; (void)indexPath;
    return ALIsPad() ? 94.0f : 88.0f;
}

- (UITableViewCell *)tableView:(UITableView *)tableView
         cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *cellID = @"AniLibertyLibraryCell";
    ALLibraryCell *cell = (ALLibraryCell *)[tableView dequeueReusableCellWithIdentifier:cellID];
    if (!cell)
        cell = [[[ALLibraryCell alloc] initWithStyle:UITableViewCellStyleDefault
                                    reuseIdentifier:cellID] autorelease];
    ALLibraryStatus status = [self statusForSection:indexPath.section];
    [cell setEntry:[[ALLibraryStore entriesForStatus:status] objectAtIndex:indexPath.row]];
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    ALLibraryStatus status = [self statusForSection:indexPath.section];
    NSDictionary *entry = [[ALLibraryStore entriesForStatus:status] objectAtIndex:indexPath.row];
    [self.navigationController pushViewController:[[[ALTitleViewController alloc]
        initWithTitle:entry] autorelease] animated:YES];
}

- (BOOL)shouldAutorotateToInterfaceOrientation:(UIInterfaceOrientation)orientation {
    return orientation != UIInterfaceOrientationPortraitUpsideDown || ALIsPad();
}

@end
