#import "about_vc.h"
#import "app_common.h"
#import "al_theme.h"
#include <math.h>

@implementation ALAboutViewController

- (id)init {
    return [super initWithStyle:UITableViewStyleGrouped];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"О приложении";
    self.view.backgroundColor = ALBackground();
    self.tableView.backgroundColor = ALBackground();
    self.tableView.backgroundView = ALTableBackground();
    self.tableView.separatorStyle = UITableViewCellSeparatorStyleSingleLine;
    ALStyleTableView(self.tableView);
    self.tableView.separatorColor = ALDarkTheme() ? ALSeparatorColor() : ALAccent();
    self.tableView.rowHeight = 50.0f;
    self.tableView.tableHeaderView = [self aboutHeader];
    self.tableView.tableFooterView = [self aboutFooter];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    self.view.backgroundColor = ALBackground();
    if ([self respondsToSelector:@selector(tableView)]) {
        UITableView *tv = [(id)self tableView];
        if ([tv isKindOfClass:[UITableView class]]) {
            ALStyleTableView(tv);
            tv.backgroundView = ALTableBackground();
            [tv reloadData];
        }
    }
    if (self.navigationController) ALStyleNavigationBar(self.navigationController.navigationBar);
}


- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    CGFloat width = self.view.bounds.size.width;
    if (width < 320.0f) width = 320.0f;

    UIView *header = self.tableView.tableHeaderView;
    if (header) {
        CGRect headerFrame = header.frame;
        headerFrame.size.width = width;
        header.frame = headerFrame;

        UIImageView *avatar = (UIImageView *)[header viewWithTag:10];
        UILabel *name = (UILabel *)[header viewWithTag:11];
        UILabel *author = (UILabel *)[header viewWithTag:12];
        CGFloat labelWidth = MAX(80.0f, width - 136.0f);
        if (avatar) avatar.frame = CGRectMake(16, 16, 88, 88);
        if (name) name.frame = CGRectMake(120, 34, labelWidth, 28);
        if (author) author.frame = CGRectMake(120, 65, labelWidth, 22);
        static CGFloat lastW;
        if (fabsf((float)(width - lastW)) > 0.5f) {
            lastW = width;
            self.tableView.tableHeaderView = header;
        }
    }

    UIView *footer = self.tableView.tableFooterView;
    if (footer) {
        CGRect footerFrame = footer.frame;
        footerFrame.size.width = width;
        footer.frame = footerFrame;
        UIView *card = [footer viewWithTag:20];
        UILabel *text = (UILabel *)[card viewWithTag:21];
        if (card) card.frame = CGRectMake(16, 12, width - 32, 150);
        if (text) text.frame = CGRectMake(12, 9, card.bounds.size.width - 24,
                                           card.bounds.size.height - 18);
        static CGFloat lastFW;
        if (fabsf((float)(width - lastFW)) > 0.5f) {
            lastFW = width;
            self.tableView.tableFooterView = footer;
        }
    }
}

- (UIView *)aboutHeader {
    CGFloat width = self.view.bounds.size.width;
    if (width < 320.0f) width = 320.0f;
    UIView *header = [[[UIView alloc] initWithFrame:CGRectMake(0, 0, width, 126)] autorelease];
    header.backgroundColor = ALBackground();
    header.autoresizingMask = UIViewAutoresizingFlexibleWidth;

    UIImageView *avatar = [[[UIImageView alloc] initWithImage:
                            [UIImage imageNamed:@"sqmrak.jpg"]] autorelease];
    avatar.frame = CGRectMake(16, 16, 88, 88);
    avatar.contentMode = UIViewContentModeScaleAspectFill;
    avatar.clipsToBounds = YES;
    avatar.layer.cornerRadius = 12.0f;
    avatar.layer.borderWidth = 2.0f;
    avatar.layer.borderColor = ALAccent().CGColor;
    avatar.tag = 10;
    [header addSubview:avatar];

    UILabel *name = [[[UILabel alloc] initWithFrame:CGRectMake(120, 34, 188, 28)] autorelease];
    name.text = @"AniLiberty v1.0.2-stable";
    name.textColor = ALText();
    name.backgroundColor = [UIColor clearColor];
    name.font = [UIFont boldSystemFontOfSize:17];
    name.adjustsFontSizeToFitWidth = YES;
    name.minimumFontSize = 13;
    name.tag = 11;
    [header addSubview:name];

    UILabel *author = [[[UILabel alloc] initWithFrame:CGRectMake(120, 65, 188, 22)] autorelease];
    author.text = @"github.com/sqmrak";
    author.textColor = ALAccent();
    author.backgroundColor = [UIColor clearColor];
    author.font = [UIFont systemFontOfSize:13];
    author.tag = 12;
    [header addSubview:author];
    return header;
}

- (UIView *)aboutFooter {
    CGFloat width = self.view.bounds.size.width;
    if (width < 320.0f) width = 320.0f;
    UIView *footer = [[[UIView alloc] initWithFrame:CGRectMake(0, 0, width, 174)] autorelease];
    footer.backgroundColor = [UIColor clearColor];
    footer.autoresizingMask = UIViewAutoresizingFlexibleWidth;

    UIView *card = ALCellBackground(NO);
    card.frame = CGRectMake(16, 12, width - 32, 150);
    card.tag = 20;
    [footer addSubview:card];

    UILabel *text = [[[UILabel alloc] initWithFrame:CGRectMake(12, 9,
                                                                 card.bounds.size.width - 24,
                                                                 card.bounds.size.height - 18)] autorelease];
    text.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    text.backgroundColor = [UIColor clearColor];
    text.textColor = ALMutedText();
    text.textAlignment = NSTextAlignmentLeft;
    text.font = [UIFont systemFontOfSize:12];
    text.numberOfLines = 0;
    text.tag = 21;
    text.text = @"Клиент AniLiberty для iOS 5-10.\n\nПросматривайте релизы и серии через публичный API. HLS-видео воспроизводится внутри приложения, а torrent-файлы сохраняются локально.\n\nСборка для armv7 и arm64.\nВерсия: aniliberty-v1.0.2-stable";
    [card addSubview:text];
    return footer;
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    (void)tableView;
    return 0;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    (void)tableView; (void)section;
    return 0;
}

- (UITableViewCell *)tableView:(UITableView *)tableView
         cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *cellID = @"AniLibertyAboutCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:cellID];
    if (!cell)
        cell = [[[ALThemeCell alloc] initWithStyle:UITableViewCellStyleValue1
                                   reuseIdentifier:cellID] autorelease];
    cell.textLabel.textColor = ALText();
    cell.detailTextLabel.textColor = ALMutedText();
    cell.backgroundColor = ALSurface();
    cell.contentView.backgroundColor = [UIColor clearColor];
    cell.backgroundView = ALCellBackground(NO);
    cell.selectedBackgroundView = ALCellBackground(YES);
    cell.accessoryType = UITableViewCellAccessoryNone;
    cell.selectionStyle = UITableViewCellSelectionStyleNone;
    cell.textLabel.text = @"Версия";
        cell.detailTextLabel.text = @"aniliberty-v1.0.2-stable";
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    (void)indexPath;
}

- (BOOL)shouldAutorotateToInterfaceOrientation:(UIInterfaceOrientation)orientation {
    return orientation != UIInterfaceOrientationPortraitUpsideDown || ALIsPad();
}

@end
