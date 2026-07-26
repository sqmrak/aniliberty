#import "watching_vc.h"
#import "app_common.h"
#import "al_theme.h"
#import "al_library.h"
#import "title_vc.h"

@interface ALWatchingViewController ()
- (void)reloadWatching;
@end

@implementation ALWatchingViewController

- (id)init {
    return [super initWithStyle:UITableViewStyleGrouped];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Смотрю";
    self.view.backgroundColor = ALBackground();
    self.tableView.backgroundColor = ALBackground();
    self.tableView.backgroundView = ALTableBackground();
    self.tableView.separatorStyle = UITableViewCellSeparatorStyleSingleLine;
    self.tableView.separatorColor = ALAccent();
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    self.view.backgroundColor = ALBackground();
    ALStyleTableView(self.tableView);
    self.tableView.backgroundView = ALTableBackground();
    self.tableView.separatorColor = ALDarkTheme() ? ALSeparatorColor() : ALAccent();
    if (self.navigationController) ALStyleNavigationBar(self.navigationController.navigationBar);
    [self reloadWatching];
}

- (void)reloadWatching {
    [self.tableView reloadData];
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    (void)tableView; (void)section;
    return [[ALLibraryStore watchingEntries] count];
}

- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath {
    (void)tableView; (void)indexPath;
    return 58.0f;
}

- (UITableViewCell *)tableView:(UITableView *)tableView
         cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *cellID = @"AniLibertyWatchingCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:cellID];
    if (!cell)
        cell = [[[ALThemeCell alloc] initWithStyle:UITableViewCellStyleSubtitle
                                   reuseIdentifier:cellID] autorelease];
    NSDictionary *entry = [[ALLibraryStore watchingEntries] objectAtIndex:indexPath.row];
    NSDictionary *episode = [entry objectForKey:@"episode"];
    NSString *number = ALString([episode objectForKey:@"number"]);
    NSString *name = ALString([episode objectForKey:@"name"]);
    NSTimeInterval time = [[entry objectForKey:@"playbackTime"] doubleValue];
    NSTimeInterval duration = [[entry objectForKey:@"duration"] doubleValue];
    cell.textLabel.text = ALString([entry objectForKey:@"title"]);
    cell.detailTextLabel.text = duration > 0
        ? [NSString stringWithFormat:@"серия %@%@  %.0f%%", number,
           name.length ? [NSString stringWithFormat:@". %@", name] : @"",
           MIN(100.0, MAX(0.0, time / duration * 100.0))]
        : [NSString stringWithFormat:@"серия %@%@", number,
           name.length ? [NSString stringWithFormat:@". %@", name] : @""];
    cell.textLabel.textColor = ALText();
    cell.detailTextLabel.textColor = ALMutedText();
    cell.backgroundColor = ALSurface();
    cell.contentView.backgroundColor = [UIColor clearColor];
    cell.backgroundView = ALCellBackground(NO);
    cell.selectedBackgroundView = ALCellBackground(YES);
    cell.accessoryType = UITableViewCellAccessoryNone;
    cell.accessoryView = ALRedDisclosureAccessory();
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    NSDictionary *entry = [[ALLibraryStore watchingEntries] objectAtIndex:indexPath.row];
    [self.navigationController pushViewController:[[[ALTitleViewController alloc]
        initWithTitle:entry] autorelease] animated:YES];
}

@end
