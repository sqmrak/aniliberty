#import "downloads_vc.h"
#import "app_common.h"
#import "al_theme.h"

@interface ALDownloadsViewController ()
@end

@implementation ALDownloadsViewController

- (id)init {
    return [super initWithStyle:UITableViewStyleGrouped];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Загрузки";
    self.view.backgroundColor = ALBackground();
    self.tableView.backgroundColor = ALBackground();
    self.tableView.backgroundView = ALTableBackground();
    self.tableView.separatorStyle = UITableViewCellSeparatorStyleSingleLine;
    self.tableView.separatorColor = ALAccent();
    self.tableView.rowHeight = 58.0f;
    _files = [[NSMutableArray alloc] init];
    self.navigationItem.rightBarButtonItem = ALRedBarButtonItem(@"Обновить", self,
                                                                  @selector(reloadFiles), 76.0f);
    [self reloadFiles];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    self.view.backgroundColor = ALBackground();
    ALStyleTableView(self.tableView);
    self.tableView.backgroundView = ALTableBackground();
    self.tableView.separatorColor = ALDarkTheme() ? ALSeparatorColor() : ALAccent();
    if (self.navigationController) ALStyleNavigationBar(self.navigationController.navigationBar);
    [self reloadFiles];
}

- (void)reloadFiles {
    [_files removeAllObjects];
    NSString *documents = [NSSearchPathForDirectoriesInDomains(NSDocumentDirectory,
                                                               NSUserDomainMask, YES) objectAtIndex:0];
    NSArray *names = [[NSFileManager defaultManager] contentsOfDirectoryAtPath:documents error:NULL];
    for (NSString *name in names) {
        if ([[[name pathExtension] lowercaseString] isEqualToString:@"torrent"])
            [_files addObject:name];
    }
    [_files sortUsingSelector:@selector(localizedCaseInsensitiveCompare:)];
    [self.tableView reloadData];
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    (void)tableView; (void)section;
    return _files.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView
         cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *cellID = @"AniLibertyDownloadCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:cellID];
    if (!cell) {
        cell = [[[ALThemeCell alloc] initWithStyle:UITableViewCellStyleSubtitle
                                   reuseIdentifier:cellID] autorelease];
    }
    cell.textLabel.textColor = ALText();
    cell.detailTextLabel.textColor = ALMutedText();
    cell.textLabel.backgroundColor = [UIColor clearColor];
    cell.detailTextLabel.backgroundColor = [UIColor clearColor];
    cell.textLabel.numberOfLines = 2;
    cell.textLabel.font = [UIFont systemFontOfSize:14];
    cell.detailTextLabel.font = [UIFont systemFontOfSize:11];
    cell.backgroundColor = ALSurface();
    cell.accessoryType = UITableViewCellAccessoryNone;
    cell.contentView.backgroundColor = [UIColor clearColor];
    cell.backgroundView = ALCellBackground(NO);
    cell.selectedBackgroundView = ALCellBackground(YES);
    NSString *filename = [_files objectAtIndex:indexPath.row];
    cell.textLabel.text = [filename stringByDeletingPathExtension];
        cell.detailTextLabel.text = @"файл torrent";
    return cell;
}

- (void)tableView:(UITableView *)tableView commitEditingStyle:(UITableViewCellEditingStyle)style
 forRowAtIndexPath:(NSIndexPath *)indexPath {
    if (style != UITableViewCellEditingStyleDelete) return;
    NSString *documents = [NSSearchPathForDirectoriesInDomains(NSDocumentDirectory,
                                                               NSUserDomainMask, YES) objectAtIndex:0];
    NSString *path = [documents stringByAppendingPathComponent:[_files objectAtIndex:indexPath.row]];
    [[NSFileManager defaultManager] removeItemAtPath:path error:NULL];
    [_files removeObjectAtIndex:indexPath.row];
    [tableView deleteRowsAtIndexPaths:[NSArray arrayWithObject:indexPath]
                     withRowAnimation:UITableViewRowAnimationFade];
}

- (BOOL)shouldAutorotateToInterfaceOrientation:(UIInterfaceOrientation)orientation {
    return orientation != UIInterfaceOrientationPortraitUpsideDown || ALIsPad();
}

- (void)dealloc {
    [_files release];
    [super dealloc];
}

@end
