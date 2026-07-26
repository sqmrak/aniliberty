#import "settings_vc.h"
#import "about_vc.h"
#import "app_common.h"
#import "al_theme.h"

@implementation ALSettingsViewController

- (id)init {
    return [super initWithStyle:UITableViewStyleGrouped];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Настройки";
    [self applyTheme];
    self.tableView.separatorStyle = UITableViewCellSeparatorStyleSingleLine;
    self.tableView.rowHeight = 50.0f;
    self.navigationItem.leftBarButtonItem = ALRedBarButtonItem(@"Готово", self,
                                                                 @selector(donePressed), 68.0f);
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(themeChanged)
                                                 name:ALThemeDidChangeNotification
                                               object:nil];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self applyTheme];
    [self.tableView reloadData];
}

- (void)applyTheme {
    self.view.backgroundColor = ALBackground();
    ALStyleTableView(self.tableView);
    self.tableView.backgroundView = ALTableBackground();
    if (self.navigationController)
        ALStyleNavigationBar(self.navigationController.navigationBar);
}

- (void)themeChanged {
    [self applyTheme];
    [self.tableView reloadData];
    UIWindow *window = self.view.window ?: [[UIApplication sharedApplication] keyWindow];
    ALApplyThemeToWindow(window);
}

- (void)openingSwitchChanged:(UISwitch *)sender {
    ALSetPlayerPreference(ALPlayerShowOpeningKey, sender.on);
}

- (void)endingSwitchChanged:(UISwitch *)sender {
    ALSetPlayerPreference(ALPlayerShowEndingKey, sender.on);
}

- (void)autoplaySwitchChanged:(UISwitch *)sender {
    ALSetPlayerPreference(ALPlayerAutoplayTitleKey, sender.on);
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
    [super dealloc];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    (void)tableView;
    return 4;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    (void)tableView;
    if (section == 0) return 1;
    if (section == 1) return 3;
    if (section == 2) return 1;
    return 2;
}

- (CGFloat)tableView:(UITableView *)tableView heightForHeaderInSection:(NSInteger)section {
    (void)tableView; (void)section;
    return 30.0f;
}

- (UIView *)tableView:(UITableView *)tableView viewForHeaderInSection:(NSInteger)section {
    (void)tableView;
    UIView *header = [[[UIView alloc] initWithFrame:CGRectZero] autorelease];
    header.backgroundColor = [UIColor clearColor];
    UILabel *label = [[[UILabel alloc] initWithFrame:CGRectMake(20, 6, 280, 20)] autorelease];
    if (section == 0) label.text = @"Внешний вид";
    else if (section == 1) label.text = @"Плеер";
    else if (section == 2) label.text = @"Подключение";
    else label.text = @"AniLiberty";
    label.textColor = ALAccent();
    label.backgroundColor = [UIColor clearColor];
    label.font = [UIFont boldSystemFontOfSize:12];
    [header addSubview:label];
    return header;
}

- (UITableViewCell *)tableView:(UITableView *)tableView
         cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *cellID = @"AniLibertySettingsCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:cellID];
    if (!cell)
        cell = [[[ALThemeCell alloc] initWithStyle:UITableViewCellStyleValue1
                                   reuseIdentifier:cellID] autorelease];

    cell.textLabel.textColor = ALText();
    cell.detailTextLabel.textColor = ALMutedText();
    cell.textLabel.backgroundColor = [UIColor clearColor];
    cell.detailTextLabel.backgroundColor = [UIColor clearColor];
    cell.backgroundColor = ALSurface();
    cell.contentView.backgroundColor = [UIColor clearColor];
    cell.backgroundView = ALCellBackground(NO);
    cell.selectedBackgroundView = ALCellBackground(YES);
    cell.accessoryView = nil;
    cell.accessoryType = UITableViewCellAccessoryNone;
    cell.selectionStyle = UITableViewCellSelectionStyleNone;
    cell.detailTextLabel.text = nil;

    if (indexPath.section == 0) {
        cell.textLabel.text = @"Тема";
        UISegmentedControl *segment = [[[UISegmentedControl alloc]
            initWithItems:[NSArray arrayWithObjects:@"Светлая", @"Тёмная", nil]] autorelease];
        segment.frame = CGRectMake(0, 0, 170.0f, 30.0f);
        segment.selectedSegmentIndex = ALDarkTheme() ? 1 : 0;
        segment.segmentedControlStyle = UISegmentedControlStyleBar;
        segment.tintColor = ALAccent();
        [segment addTarget:self action:@selector(themeSegmentChanged:)
          forControlEvents:UIControlEventValueChanged];
        cell.accessoryView = segment;
    } else if (indexPath.section == 1) {
        UISwitch *toggle = [[[UISwitch alloc] initWithFrame:CGRectZero] autorelease];
        toggle.onTintColor = ALAccent();
        cell.accessoryView = toggle;
        if (indexPath.row == 0) {
            cell.textLabel.text = @"Пропуск заставки";
            toggle.on = ALPlayerShowOpeningButton();
            [toggle addTarget:self action:@selector(openingSwitchChanged:)
             forControlEvents:UIControlEventValueChanged];
        } else if (indexPath.row == 1) {
            cell.textLabel.text = @"Пропуск концовки";
            toggle.on = ALPlayerShowEndingButton();
            [toggle addTarget:self action:@selector(endingSwitchChanged:)
             forControlEvents:UIControlEventValueChanged];
        } else {
            cell.textLabel.text = @"Автопродолжение";
            toggle.on = ALPlayerAutoplayFromTitle();
            [toggle addTarget:self action:@selector(autoplaySwitchChanged:)
             forControlEvents:UIControlEventValueChanged];
        }
    } else if (indexPath.section == 2) {
        cell.textLabel.text = @"API";
        cell.detailTextLabel.text = @"публичный v1";
    } else if (indexPath.row == 0) {
        cell.textLabel.text = @"Версия";
        cell.detailTextLabel.text = @"aniliberty-v1.0.1-stable";
    } else {
        cell.textLabel.text = @"О приложении";
        cell.detailTextLabel.text = @"AniLiberty";
        cell.accessoryView = ALRedDisclosureAccessory();
        cell.selectionStyle = UITableViewCellSelectionStyleGray;
    }
    return cell;
}

- (void)themeSegmentChanged:(UISegmentedControl *)segment {
    BOOL dark = (segment.selectedSegmentIndex == 1);
    if (dark == ALDarkTheme()) return;
    ALSetDarkTheme(dark);
    [self.tableView reloadData];
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (indexPath.section == 3 && indexPath.row == 1)
        [self.navigationController pushViewController:[[[ALAboutViewController alloc] init]
                                                       autorelease] animated:YES];
}

- (void)donePressed {
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (BOOL)shouldAutorotateToInterfaceOrientation:(UIInterfaceOrientation)orientation {
    return orientation != UIInterfaceOrientationPortraitUpsideDown || ALIsPad();
}

@end
