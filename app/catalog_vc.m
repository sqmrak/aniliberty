#import "catalog_vc.h"
#import "app_common.h"
#import "al_theme.h"
#import "al_api.h"
#import "settings_vc.h"
#import "title_vc.h"
#include <math.h>

@interface ALTitleCell : UITableViewCell {
    UIImageView *_posterView;
    UILabel *_titleLabel;
    UILabel *_metaLabel;
    UILabel *_summaryLabel;
    NSString *_posterURL;
}
- (void)setTitleText:(NSString *)title meta:(NSString *)meta summary:(NSString *)summary;
- (void)loadPoster:(NSString *)url;
@end

@implementation ALTitleCell

- (id)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)reuseIdentifier {
    self = [super initWithStyle:style reuseIdentifier:reuseIdentifier];
    if (self) {
        self.backgroundColor = [UIColor clearColor];
        self.contentView.backgroundColor = [UIColor clearColor];
        self.selectionStyle = UITableViewCellSelectionStyleGray;

        _posterView = [[UIImageView alloc] initWithImage:ALPlaceholderImage()];
        _posterView.contentMode = UIViewContentModeScaleAspectFill;
        _posterView.clipsToBounds = YES;
        _posterView.layer.cornerRadius = 7.0f;
        _posterView.layer.borderWidth = 1.0f;
        _posterView.layer.borderColor = ALChipBorder().CGColor;
        [self.contentView addSubview:_posterView];

        _titleLabel = [[UILabel alloc] initWithFrame:CGRectZero];
        _titleLabel.backgroundColor = [UIColor clearColor];
        _titleLabel.textColor = ALText();
        _titleLabel.font = [UIFont boldSystemFontOfSize:16.0f];
        _titleLabel.numberOfLines = 2;
        [self.contentView addSubview:_titleLabel];

        _metaLabel = [[UILabel alloc] initWithFrame:CGRectZero];
        _metaLabel.backgroundColor = [UIColor clearColor];
        _metaLabel.textColor = ALAccent();
        _metaLabel.font = [UIFont systemFontOfSize:12.0f];
        [self.contentView addSubview:_metaLabel];

        _summaryLabel = [[UILabel alloc] initWithFrame:CGRectZero];
        _summaryLabel.backgroundColor = [UIColor clearColor];
        _summaryLabel.textColor = ALMutedText();
        _summaryLabel.font = [UIFont systemFontOfSize:12.0f];
        _summaryLabel.numberOfLines = 2;
        [self.contentView addSubview:_summaryLabel];
    }
    return self;
}

- (void)prepareForReuse {
    [super prepareForReuse];
    [_posterURL release];
    _posterURL = nil;
    _posterView.image = ALPlaceholderImage();
    _titleLabel.text = nil;
    _metaLabel.text = nil;
    _summaryLabel.text = nil;
}

- (void)setTitleText:(NSString *)title meta:(NSString *)meta summary:(NSString *)summary {
    _titleLabel.text = title;
    _metaLabel.text = meta;
    _summaryLabel.text = summary;
}

- (void)loadPoster:(NSString *)url {
    [_posterURL release];
    _posterURL = [url copy];
    _posterView.image = ALPlaceholderImage();
    if (!url.length) return;

    NSURLRequest *request = [NSURLRequest requestWithURL:
                             [NSURL URLWithString:ALAbsoluteURL(url)]
                                             cachePolicy:NSURLRequestUseProtocolCachePolicy
                                         timeoutInterval:20.0];
    ALTitleCell *target = [self retain];
    NSString *expectedURL = url;
    [NSURLConnection sendAsynchronousRequest:request
                                       queue:[NSOperationQueue mainQueue]
                           completionHandler:^(NSURLResponse *response, NSData *data, NSError *error) {
        (void)response;
        if (!error && data.length && [target->_posterURL isEqualToString:expectedURL]) {
            UIImage *image = [UIImage imageWithData:data];
            if (image) target->_posterView.image = image;
        }
        [target release];
    }];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    _titleLabel.textColor = ALText();
    _metaLabel.textColor = ALAccent();
    _summaryLabel.textColor = ALMutedText();
    _posterView.layer.borderColor = ALChipBorder().CGColor;
    CGRect bounds = self.contentView.bounds;
    CGFloat posterSide = MIN(88.0f, MAX(76.0f, bounds.size.height - 18.0f));
    CGFloat left = 12.0f;
    CGFloat top = floorf((bounds.size.height - posterSide) / 2.0f);
    _posterView.frame = CGRectMake(left, top, posterSide, posterSide);

    CGFloat textX = left + posterSide + 13.0f;
    CGFloat textWidth = MAX(70.0f, bounds.size.width - textX - 28.0f);
    _titleLabel.frame = CGRectMake(textX, top - 1.0f, textWidth, 39.0f);
    _metaLabel.frame = CGRectMake(textX, top + 39.0f, textWidth, 18.0f);
    _summaryLabel.frame = CGRectMake(textX, top + 58.0f, textWidth, posterSide - 58.0f);
}

- (void)dealloc {
    [_posterView release];
    [_titleLabel release];
    [_metaLabel release];
    [_summaryLabel release];
    [_posterURL release];
    [super dealloc];
}

@end

@interface ALCatalogViewController ()
- (void)loadUpdates;
- (void)loadGenres;
- (void)searchTitles:(NSString *)query;
- (void)loadGenre:(NSInteger)genreId name:(NSString *)name;
- (void)settingsPressed;
- (void)randomReleasePressed;
- (void)schedulePressed;
- (void)refreshFeatured;
- (void)refreshGenreChips;
- (void)genreChipPressed:(UIButton *)button;
- (void)openTitleAtIndex:(NSUInteger)index;
- (void)featuredPressed:(UIButton *)button;
- (void)layoutHomeHeader;
- (void)updateSectionTitle;
@end

@implementation ALCatalogViewController

- (id)init {
    return [super initWithStyle:UITableViewStyleGrouped];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"AniLiberty";
    self.tableView.separatorStyle = UITableViewCellSeparatorStyleNone;
    self.tableView.rowHeight = 108.0f;
    _api = [[ALAPI alloc] init];
    _titles = [[NSMutableArray alloc] init];
    _genres = [[NSMutableArray alloc] init];
    _selectedGenreId = 0;
    _selectedGenreName = nil;

    self.navigationItem.leftBarButtonItem = ALRedBarButtonItem(@"Обновить", self,
                                                                 @selector(reloadPressed), 76.0f);
    self.navigationItem.rightBarButtonItem = ALRedBarButtonItem(@"Настройки", self,
                                                                  @selector(settingsPressed), 84.0f);

    [self buildHomeHeader];
    [self applyTheme];
    [self loadGenres];
    [self loadUpdates];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(applyTheme)
                                                 name:ALThemeDidChangeNotification
                                               object:nil];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self applyTheme];
}

- (void)applyTheme {
    self.view.backgroundColor = ALBackground();
    ALStyleTableView(self.tableView);
    self.tableView.backgroundView = ALTableBackground();
    if (self.navigationController)
        ALStyleNavigationBar(self.navigationController.navigationBar);
    if (_homeHeader) _homeHeader.backgroundColor = ALBackground();
    if (_searchBar) ALStyleSearchBar(_searchBar);
    if (_expectedLabel) _expectedLabel.textColor = ALText();
    if (_statusLabel) _statusLabel.textColor = ALMutedText();
    if (_scheduleButton) [_scheduleButton setTitleColor:ALAccent() forState:UIControlStateNormal];
    [self refreshGenreChips];
    [self.tableView reloadData];
}

- (void)reloadPressed {
    if (_selectedGenreId > 0)
        [self loadGenre:_selectedGenreId name:_selectedGenreName];
    else
        [self loadUpdates];
    if (!_genres.count) [self loadGenres];
}

- (void)layoutHomeHeader {
    if (!_homeHeader || _lastHeaderWidth < -1.0f) return;
    CGFloat width = MAX(320.0f, self.view.bounds.size.width);
    CGFloat genresH = 40.0f;
    CGFloat headerHeight = ALIsPad() ? 288.0f : 272.0f;
    CGFloat featuredHeight = ALIsPad() ? 148.0f : 132.0f;
    _homeHeader.frame = CGRectMake(0, 0, width, headerHeight);
    _searchBar.frame = CGRectMake(0, 6, width, 44);
    _genresScroll.frame = CGRectMake(0, 52, width, genresH);
    _expectedLabel.frame = CGRectMake(16, 96, MAX(80.0f, width - 160.0f), 27);
    _scheduleButton.frame = CGRectMake(width - 126, 96, 112, 27);
    _featuredScroll.frame = CGRectMake(10, 128, width - 20, featuredHeight);
    _statusLabel.frame = CGRectMake(16, headerHeight - 20, width - 32, 20);
    /* reassign header once per width change (avoid nested layout loops) */
    if (fabsf((float)(width - _lastHeaderWidth)) > 0.5f) {
        _lastHeaderWidth = width;
        CGFloat busy = _lastHeaderWidth;
        _lastHeaderWidth = -2.0f;
        self.tableView.tableHeaderView = _homeHeader;
        _lastHeaderWidth = busy;
        /* resize featured frames only */
        CGFloat side = ALIsPad() ? 116.0f : 92.0f;
        CGFloat gap = 12.0f;
        NSUInteger index = 0;
        for (UIView *view in _featuredScroll.subviews) {
            if (![view isKindOfClass:[UIImageView class]] &&
                ![view isKindOfClass:[UIButton class]]) continue;
            if ([view isKindOfClass:[UIImageView class]]) {
                view.frame = CGRectMake(gap + index * (side + gap), 0, side, side + 18);
                index++;
            } else if ([view isKindOfClass:[UIButton class]] && view.tag > 0) {
                NSUInteger i = (NSUInteger)view.tag - 1;
                view.frame = CGRectMake(gap + i * (side + gap), 0, side, side + 18);
            }
        }
        _featuredScroll.contentSize = CGSizeMake(gap + index * (side + gap),
                                                   _featuredScroll.bounds.size.height);
    }
}

- (void)buildHomeHeader {
    CGFloat width = MAX(320.0f, self.view.bounds.size.width);
    CGFloat headerHeight = ALIsPad() ? 288.0f : 272.0f;
    CGFloat featuredHeight = ALIsPad() ? 148.0f : 132.0f;
    _homeHeader = [[UIView alloc] initWithFrame:CGRectMake(0, 0, width, headerHeight)];
    _homeHeader.backgroundColor = ALBackground();
    _homeHeader.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    _lastHeaderWidth = width;

    _searchBar = [[UISearchBar alloc] initWithFrame:CGRectMake(0, 6, width, 44)];
    _searchBar.delegate = self;
    _searchBar.placeholder = @"поиск по названию";
    _searchBar.autocapitalizationType = UITextAutocapitalizationTypeNone;
    _searchBar.autocorrectionType = UITextAutocorrectionTypeNo;
    ALStyleSearchBar(_searchBar);
    [_homeHeader addSubview:_searchBar];

    _genresScroll = [[UIScrollView alloc] initWithFrame:CGRectMake(0, 52, width, 40)];
    _genresScroll.backgroundColor = [UIColor clearColor];
    _genresScroll.showsHorizontalScrollIndicator = NO;
    _genresScroll.alwaysBounceHorizontal = YES;
    _genresScroll.delaysContentTouches = NO;
    _genresScroll.canCancelContentTouches = YES;
    [_homeHeader addSubview:_genresScroll];

    _expectedLabel = [[UILabel alloc] initWithFrame:CGRectMake(16, 96, width - 160, 27)];
    _expectedLabel.text = @"Ожидается";
    _expectedLabel.textColor = ALText();
    _expectedLabel.font = [UIFont boldSystemFontOfSize:18.0f];
    _expectedLabel.backgroundColor = [UIColor clearColor];
    [_homeHeader addSubview:_expectedLabel];

    _scheduleButton = [[UIButton buttonWithType:UIButtonTypeCustom] retain];
    _scheduleButton.frame = CGRectMake(width - 126, 96, 112, 27);
    [_scheduleButton setTitle:@"расписание  >" forState:UIControlStateNormal];
    [_scheduleButton setTitleColor:ALAccent() forState:UIControlStateNormal];
    _scheduleButton.titleLabel.font = [UIFont boldSystemFontOfSize:14.0f];
    _scheduleButton.contentHorizontalAlignment = UIControlContentHorizontalAlignmentRight;
    [_scheduleButton addTarget:self action:@selector(schedulePressed)
              forControlEvents:UIControlEventTouchUpInside];
    [_homeHeader addSubview:_scheduleButton];

    _featuredScroll = [[UIScrollView alloc] initWithFrame:CGRectMake(10, 128,
                                                                       width - 20,
                                                                       featuredHeight)];
    _featuredScroll.backgroundColor = [UIColor clearColor];
    _featuredScroll.showsHorizontalScrollIndicator = NO;
    _featuredScroll.alwaysBounceHorizontal = YES;
    [_homeHeader addSubview:_featuredScroll];

    _statusLabel = [[UILabel alloc] initWithFrame:CGRectMake(16, headerHeight - 20,
                                                              width - 32, 20)];
    _statusLabel.backgroundColor = [UIColor clearColor];
    _statusLabel.textColor = ALMutedText();
    _statusLabel.font = [UIFont systemFontOfSize:11.0f];
    _statusLabel.textAlignment = NSTextAlignmentCenter;
    _statusLabel.hidden = YES;
    [_homeHeader addSubview:_statusLabel];

    self.tableView.tableHeaderView = _homeHeader;
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    [self layoutHomeHeader];
}

- (void)willAnimateRotationToInterfaceOrientation:(UIInterfaceOrientation)orientation
                                         duration:(NSTimeInterval)duration {
    (void)orientation; (void)duration;
    [self layoutHomeHeader];
    [self.tableView reloadData];
}

- (void)loadUpdates {
    _selectedGenreId = 0;
    [_selectedGenreName release];
    _selectedGenreName = nil;
    [self refreshGenreChips];
    [self updateSectionTitle];
    _statusLabel.hidden = NO;
    _statusLabel.text = @"загрузка обновлений";
    [_api updatesWithCompletion:^(id object, NSError *error) {
        if (error) {
            _statusLabel.text = [error localizedDescription];
            _statusLabel.hidden = NO;
            return;
        }
        [_titles removeAllObjects];
        if ([object isKindOfClass:[NSArray class]]) [_titles addObjectsFromArray:object];
        [self refreshFeatured];
        _statusLabel.hidden = YES;
        [self.tableView reloadData];
    }];
}

- (void)loadGenres {
    [_api genresWithCompletion:^(id object, NSError *error) {
        if (error) {
            _statusLabel.hidden = NO;
            _statusLabel.text = [NSString stringWithFormat:@"жанры: %@",
                                 [error localizedDescription]];
            return;
        }
        if (![object isKindOfClass:[NSArray class]]) return;
        [_genres removeAllObjects];
        for (id item in (NSArray *)object) {
            if (![item isKindOfClass:[NSDictionary class]]) continue;
            NSDictionary *g = (NSDictionary *)item;
            if ([[g objectForKey:@"id"] integerValue] > 0 &&
                ALString([g objectForKey:@"name"]).length)
                [_genres addObject:g];
        }
        /* sort genre chips by name */
        [_genres sortUsingComparator:^NSComparisonResult(NSDictionary *a, NSDictionary *b) {
            return [ALString([a objectForKey:@"name"])
                    localizedCaseInsensitiveCompare:ALString([b objectForKey:@"name"])];
        }];
        [self refreshGenreChips];
    }];
}

- (void)loadGenre:(NSInteger)genreId name:(NSString *)name {
    if (genreId <= 0) {
        [self loadUpdates];
        return;
    }
    _selectedGenreId = genreId;
    [_selectedGenreName release];
    _selectedGenreName = [name copy];
    _searchBar.text = @"";
    [self refreshGenreChips];
    [self updateSectionTitle];
    _statusLabel.hidden = NO;
    _statusLabel.text = [NSString stringWithFormat:@"загрузка: %@", name ?: @"жанр"];
    [_api catalogWithGenreId:genreId limit:40 completion:^(id object, NSError *error) {
        if (error) {
            _statusLabel.text = [error localizedDescription];
            _statusLabel.hidden = NO;
            return;
        }
        [_titles removeAllObjects];
        if ([object isKindOfClass:[NSArray class]]) [_titles addObjectsFromArray:object];
        [self refreshFeatured];
        if (!_titles.count) {
            _statusLabel.hidden = NO;
            _statusLabel.text = @"в этом жанре пока пусто";
        } else {
            _statusLabel.hidden = NO;
            _statusLabel.text = [NSString stringWithFormat:@"%@ · %lu",
                                 name ?: @"жанр", (unsigned long)_titles.count];
        }
        [self.tableView reloadData];
        [self.tableView setContentOffset:CGPointMake(0, -self.tableView.contentInset.top)
                                 animated:YES];
    }];
}

- (void)refreshGenreChips {
    NSArray *old = [[_genresScroll.subviews copy] autorelease];
    for (UIView *v in old) [v removeFromSuperview];

    CGFloat x = 12.0f;
    CGFloat h = 30.0f;
    CGFloat y = 5.0f;

    UIButton *all = [UIButton buttonWithType:UIButtonTypeCustom];
    NSString *allTitle = @"  Все  ";
    CGSize allSize = [allTitle sizeWithFont:[UIFont boldSystemFontOfSize:12.0f]];
    all.frame = CGRectMake(x, y, MAX(48.0f, allSize.width + 16.0f), h);
    [all setTitle:allTitle forState:UIControlStateNormal];
    all.titleLabel.font = [UIFont boldSystemFontOfSize:12.0f];
    all.layer.cornerRadius = 15.0f;
    all.layer.borderWidth = 1.0f;
    all.tag = 0;
    BOOL allOn = (_selectedGenreId == 0);
    all.backgroundColor = allOn ? ALAccent() : ALSurface();
    [all setTitleColor:(allOn ? [UIColor whiteColor] : ALAccent()) forState:UIControlStateNormal];
    all.layer.borderColor = ALAccent().CGColor;
    [all addTarget:self action:@selector(genreChipPressed:)
  forControlEvents:UIControlEventTouchUpInside];
    [_genresScroll addSubview:all];
    x += all.frame.size.width + 8.0f;

    for (NSUInteger i = 0; i < _genres.count; i++) {
        NSDictionary *g = [_genres objectAtIndex:i];
        NSString *name = ALString([g objectForKey:@"name"]);
        NSInteger gid = [[g objectForKey:@"id"] integerValue];
        if (!name.length || gid <= 0) continue;
        NSString *title = [NSString stringWithFormat:@"  %@  ", name];
        CGSize sz = [title sizeWithFont:[UIFont systemFontOfSize:12.0f]];
        UIButton *chip = [UIButton buttonWithType:UIButtonTypeCustom];
        chip.frame = CGRectMake(x, y, MAX(44.0f, sz.width + 14.0f), h);
        [chip setTitle:title forState:UIControlStateNormal];
        chip.titleLabel.font = [UIFont systemFontOfSize:12.0f];
        chip.layer.cornerRadius = 15.0f;
        chip.layer.borderWidth = 1.0f;
        chip.tag = gid;
        BOOL on = (_selectedGenreId == gid);
        chip.backgroundColor = on ? ALAccent() : ALSurface();
        [chip setTitleColor:(on ? [UIColor whiteColor] : ALText()) forState:UIControlStateNormal];
        chip.layer.borderColor = (on ? ALAccent() : ALChipBorder()).CGColor;
        [chip addTarget:self action:@selector(genreChipPressed:)
       forControlEvents:UIControlEventTouchUpInside];
        [_genresScroll addSubview:chip];
        x += chip.frame.size.width + 8.0f;
    }
    _genresScroll.contentSize = CGSizeMake(x + 4.0f, _genresScroll.bounds.size.height);
}

- (void)genreChipPressed:(UIButton *)button {
    [_searchBar resignFirstResponder];
    if (button.tag <= 0) {
        [self loadUpdates];
        return;
    }
    /* name from genre list (button title has padding) */
    NSString *name = nil;
    for (NSDictionary *g in _genres) {
        if ([[g objectForKey:@"id"] integerValue] == button.tag) {
            name = ALString([g objectForKey:@"name"]);
            break;
        }
    }
    if (!name.length) {
        name = [[button titleForState:UIControlStateNormal]
                stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    }
    [self loadGenre:button.tag name:name];
}

- (void)updateSectionTitle {
    if (!_sectionTitleLabel) return;
    if (_selectedGenreId > 0 && _selectedGenreName.length)
        _sectionTitleLabel.text = _selectedGenreName;
    else
        _sectionTitleLabel.text = @"Обновления";
}

- (void)searchTitles:(NSString *)query {
    _selectedGenreId = 0;
    [_selectedGenreName release];
    _selectedGenreName = nil;
    [self refreshGenreChips];
    [self updateSectionTitle];
    _statusLabel.hidden = NO;
    _statusLabel.text = @"поиск";
    [_api search:query completion:^(id object, NSError *error) {
        if (error) {
            _statusLabel.text = [error localizedDescription];
            _statusLabel.hidden = NO;
            return;
        }
        [_titles removeAllObjects];
        if ([object isKindOfClass:[NSArray class]]) [_titles addObjectsFromArray:object];
        [self refreshFeatured];
        _statusLabel.hidden = YES;
        [self.tableView reloadData];
    }];
}

- (void)refreshFeatured {
    NSArray *oldViews = [[_featuredScroll.subviews copy] autorelease];
    for (UIView *view in oldViews) [view removeFromSuperview];

    CGFloat side = ALIsPad() ? 116.0f : 92.0f;
    CGFloat gap = 12.0f;
    NSUInteger count = MIN((NSUInteger)5, _titles.count);
    for (NSUInteger index = 0; index < count; index++) {
        NSDictionary *title = [_titles objectAtIndex:index];
        CGFloat x = gap + index * (side + gap);
        UIImageView *poster = [[[UIImageView alloc] initWithFrame:CGRectMake(x, 0, side, side + 18)] autorelease];
        poster.image = ALPlaceholderImage();
        poster.contentMode = UIViewContentModeScaleAspectFill;
        poster.clipsToBounds = YES;
        poster.layer.cornerRadius = 8.0f;
        poster.layer.borderWidth = 1.0f;
        poster.layer.borderColor = ALChipBorder().CGColor;
        [_featuredScroll addSubview:poster];
        ALLoadImage(ALPosterURL(title), poster);

        UIButton *hit = [UIButton buttonWithType:UIButtonTypeCustom];
        hit.frame = poster.frame;
        hit.tag = index + 1;
        [hit addTarget:self action:@selector(featuredPressed:)
          forControlEvents:UIControlEventTouchUpInside];
        [_featuredScroll addSubview:hit];
    }
    _featuredScroll.contentSize = CGSizeMake(gap + count * (side + gap), _featuredScroll.bounds.size.height);
}

- (void)featuredPressed:(UIButton *)button {
    if (button.tag > 0) [self openTitleAtIndex:button.tag - 1];
}

- (void)openTitleAtIndex:(NSUInteger)index {
    if (index >= _titles.count) return;
    NSDictionary *title = [_titles objectAtIndex:index];
    ALTitleViewController *controller = [[[ALTitleViewController alloc] initWithTitle:title]
                                         autorelease];
    [self.navigationController pushViewController:controller animated:YES];
}

- (void)searchBarSearchButtonClicked:(UISearchBar *)searchBar {
    NSString *query = [searchBar.text stringByTrimmingCharactersInSet:
                       [NSCharacterSet whitespaceAndNewlineCharacterSet]];
    [searchBar resignFirstResponder];
    if (query.length) [self searchTitles:query];
    else if (_selectedGenreId > 0) [self loadGenre:_selectedGenreId name:_selectedGenreName];
    else [self loadUpdates];
}

- (void)searchBar:(UISearchBar *)searchBar textDidChange:(NSString *)searchText {
    (void)searchBar;
    if (!searchText.length && _selectedGenreId == 0) {
    }
}

- (void)settingsPressed {
    ALSettingsViewController *settings = [[[ALSettingsViewController alloc] init] autorelease];
    UINavigationController *navigation = [[[UINavigationController alloc]
        initWithRootViewController:settings] autorelease];
    ALStyleNavigationBar(navigation.navigationBar);
    [self presentViewController:navigation animated:YES completion:nil];
}

- (void)randomReleasePressed {
    if (!_titles.count) return;
    NSUInteger index = (NSUInteger)(arc4random() % _titles.count);
    [self openTitleAtIndex:index];
}

- (void)schedulePressed {
    [_searchBar resignFirstResponder];
    _statusLabel.hidden = NO;
    _statusLabel.text = @"расписание использует текущие релизы";
    [self.tableView setContentOffset:CGPointMake(0, -self.tableView.contentInset.top)
                             animated:YES];
}

- (UIView *)tableView:(UITableView *)tableView viewForHeaderInSection:(NSInteger)section {
    (void)tableView; (void)section;
    CGFloat width = self.view.bounds.size.width;
    UIView *header = [[[UIView alloc] initWithFrame:CGRectMake(0, 0, width, 58)] autorelease];
    header.backgroundColor = [UIColor clearColor];
    UILabel *label = [[[UILabel alloc] initWithFrame:CGRectMake(16, 7, width - 170, 29)] autorelease];
    if (_selectedGenreId > 0 && _selectedGenreName.length)
        label.text = _selectedGenreName;
    else
        label.text = @"Обновления";
    label.textColor = ALText();
    label.font = [UIFont boldSystemFontOfSize:20.0f];
    label.backgroundColor = [UIColor clearColor];
    _sectionTitleLabel = label;
    [header addSubview:label];

    UIButton *random = [UIButton buttonWithType:UIButtonTypeCustom];
    random.frame = CGRectMake(width - 154, 7, 138, 34);
    [random setTitle:@"случайный релиз" forState:UIControlStateNormal];
    [random setTitleColor:ALAccent() forState:UIControlStateNormal];
    random.titleLabel.font = [UIFont boldSystemFontOfSize:12.0f];
    random.layer.cornerRadius = 7.0f;
    random.layer.borderWidth = 1.0f;
    random.layer.borderColor = ALColor(0.90f, 0.72f, 0.72f, 1.0f).CGColor;
    [random addTarget:self action:@selector(randomReleasePressed)
     forControlEvents:UIControlEventTouchUpInside];
    [header addSubview:random];
    return header;
}

- (CGFloat)tableView:(UITableView *)tableView heightForHeaderInSection:(NSInteger)section {
    (void)tableView; (void)section;
    return 58.0f;
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    (void)tableView;
    return 1;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    (void)tableView; (void)section;
    return _titles.count;
}

- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath {
    (void)tableView; (void)indexPath;
    return ALIsPad() ? 124.0f : 108.0f;
}

- (UITableViewCell *)tableView:(UITableView *)tableView
         cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *cellID = @"AniLibertyTitleCell";
    ALTitleCell *cell = (ALTitleCell *)[tableView dequeueReusableCellWithIdentifier:cellID];
    if (!cell)
        cell = [[[ALTitleCell alloc] initWithStyle:UITableViewCellStyleDefault
                                   reuseIdentifier:cellID] autorelease];
    NSDictionary *title = [_titles objectAtIndex:indexPath.row];
    NSDictionary *typeData = [title objectForKey:@"type"];
    NSString *type = [typeData isKindOfClass:[NSDictionary class]]
        ? ALString([typeData objectForKey:@"description"]) : ALString(typeData);
    NSString *year = ALString([title objectForKey:@"year"]);
    NSString *meta = type.length && year.length
        ? [NSString stringWithFormat:@"%@ · %@", type, year]
        : (type.length ? type : year);
    NSString *summary = ALString([title objectForKey:@"description"]);
    if (!summary.length) summary = ALString([title objectForKey:@"announce"]);
    [cell setTitleText:ALTitleName(title) meta:meta summary:summary];
    [cell loadPoster:ALPosterURL(title)];
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    [self openTitleAtIndex:indexPath.row];
}

- (BOOL)shouldAutorotateToInterfaceOrientation:(UIInterfaceOrientation)orientation {
    return orientation != UIInterfaceOrientationPortraitUpsideDown || ALIsPad();
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
    [_api release];
    [_titles release];
    [_genres release];
    [_selectedGenreName release];
    [_homeHeader release];
    [_searchBar release];
    [_genresScroll release];
    [_expectedLabel release];
    [_scheduleButton release];
    [_featuredScroll release];
    [_statusLabel release];
    [super dealloc];
}

@end
