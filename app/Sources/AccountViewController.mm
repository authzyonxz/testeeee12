#import "AccountViewController.h"
#import "XAccess.h"
#import "XInjectionService.h"
#import "XTheme.h"
#import <sys/sysctl.h>

static NSString *OSBuildString(void) {
    size_t size = 0;
    sysctlbyname("kern.osversion", NULL, &size, NULL, 0);
    char *buffer = (char *)malloc(size + 1);
    if (buffer) {
        sysctlbyname("kern.osversion", buffer, &size, NULL, 0);
        NSString *build = [NSString stringWithUTF8String:buffer];
        free(buffer);
        return build;
    }
    return @"";
}

static UIColor *HexAccentLight(void) {
    return [UIColor colorWithRed:0x8A / 255.0 green:0x6B / 255.0 blue:0xFF / 255.0 alpha:1.0];
}

@interface AccountViewController ()
@property (nonatomic, strong) UILabel *batteryLabel;
@end

@implementation AccountViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = NSLocalizedString(@"tab.account", nil);
    self.navigationController.navigationBar.prefersLargeTitles = YES;
    self.navigationItem.largeTitleDisplayMode = UINavigationItemLargeTitleDisplayModeAlways;
    [UIDevice currentDevice].batteryMonitoringEnabled = YES;

    self.view.backgroundColor = [XTheme background];
    self.tableView.backgroundColor = [XTheme background];
    self.tableView.separatorStyle = UITableViewCellSeparatorStyleNone;
    self.tableView.contentInset = UIEdgeInsetsMake(8, 0, 16, 0);
    self.tableView.tableHeaderView = [self buildDeviceHeader];
}

- (UIView *)buildDeviceHeader {
    CGFloat width = self.view.bounds.size.width;
    UIView *wrap = [[UIView alloc] initWithFrame:CGRectMake(0, 0, width, 172)];

    UIView *card = [[UIView alloc] initWithFrame:CGRectMake(16, 8, width - 32, 156)];
    card.layer.cornerRadius = 20;
    card.layer.cornerCurve = kCACornerCurveContinuous;
    card.clipsToBounds = YES;
    [card.layer addSublayer:[XTheme gradientFrom:[XTheme accent]
                                             to:HexAccentLight()
                                          frame:card.bounds]];
    [wrap addSubview:card];

    UIImageView *icon = [[UIImageView alloc] initWithFrame:CGRectMake(18, 18, 30, 30)];
    if (@available(iOS 13.0, *)) {
        icon.image = [UIImage systemImageNamed:@"iphone"];
    }
    icon.tintColor = [UIColor whiteColor];
    icon.contentMode = UIViewContentModeScaleAspectFit;
    [card addSubview:icon];

    UILabel *title = [[UILabel alloc] initWithFrame:CGRectMake(56, 18, width - 90, 22)];
    title.text = @"iOS";
    title.font = [UIFont systemFontOfSize:19 weight:UIFontWeightBold];
    title.textColor = [UIColor whiteColor];
    [card addSubview:title];

    UILabel *version = [[UILabel alloc] initWithFrame:CGRectMake(56, 42, width - 90, 16)];
    version.text = [NSString stringWithFormat:@"%@ (%@)",
        [UIDevice currentDevice].systemVersion, OSBuildString()];
    version.font = [UIFont systemFontOfSize:12 weight:UIFontWeightMedium];
    version.textColor = [UIColor colorWithWhite:1.0 alpha:0.85];
    [card addSubview:version];

    // bateria
    UILabel *batteryTitle = [[UILabel alloc] initWithFrame:CGRectMake(18, 74, 120, 16)];
    batteryTitle.text = NSLocalizedString(@"account.battery", nil);
    batteryTitle.font = [UIFont systemFontOfSize:12 weight:UIFontWeightSemibold];
    batteryTitle.textColor = [UIColor colorWithWhite:1.0 alpha:0.85];
    [card addSubview:batteryTitle];

    float level = [UIDevice currentDevice].batteryLevel;
    UILabel *batteryValue = [[UILabel alloc] initWithFrame:CGRectMake(width - 120, 74, 88, 16)];
    batteryValue.textAlignment = NSTextAlignmentRight;
    batteryValue.text = level < 0
        ? NSLocalizedString(@"account.battery.unknown", nil)
        : [NSString stringWithFormat:@"%.0f%%", level * 100.0f];
    batteryValue.font = [UIFont systemFontOfSize:13 weight:UIFontWeightBold];
    batteryValue.textColor = [UIColor whiteColor];
    [card addSubview:batteryValue];

    UIProgressView *bar = [[UIProgressView alloc]
        initWithFrame:CGRectMake(18, 96, width - 68, 4)];
    bar.progressTintColor = [UIColor whiteColor];
    bar.trackTintColor = [UIColor colorWithWhite:1.0 alpha:0.25];
    bar.progress = level < 0 ? 0 : level;
    [card addSubview:bar];

    // compatibilidade
    BOOL compatible = [XAccess isIOSCompatible];
    UILabel *pill = [[UILabel alloc] initWithFrame:CGRectMake(18, 116, 150, 26)];
    pill.text = NSLocalizedString(
        compatible ? @"account.compatible.yes" : @"account.compatible.no", nil);
    pill.font = [UIFont systemFontOfSize:12 weight:UIFontWeightBold];
    pill.textColor = [UIColor whiteColor];
    pill.textAlignment = NSTextAlignmentCenter;
    pill.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.25];
    pill.layer.cornerRadius = 13;
    pill.clipsToBounds = YES;
    [card addSubview:pill];

    return wrap;
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return 2;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return section == 0 ? 2 : 1;
}

- (UIView *)tableView:(UITableView *)tableView viewForHeaderInSection:(NSInteger)section {
    UILabel *label = [[UILabel alloc] initWithFrame:CGRectMake(18, 10, 300, 20)];
    label.font = [UIFont systemFontOfSize:12 weight:UIFontWeightSemibold];
    label.textColor = [XTheme textSecondary];
    label.text = section == 0
        ? NSLocalizedString(@"account.access", nil)
        : NSLocalizedString(@"account.about", nil);
    UIView *wrap = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 320, 34)];
    [wrap addSubview:label];
    return wrap;
}

- (CGFloat)tableView:(UITableView *)tableView heightForHeaderInSection:(NSInteger)section {
    return 34;
}

- (UITableViewCell *)tableView:(UITableView *)tableView
         cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *const cellId = @"AccountCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:cellId];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1
                                      reuseIdentifier:cellId];
        cell.backgroundColor = [XTheme card];
        cell.textLabel.textColor = [XTheme textPrimary];
        cell.textLabel.font = [UIFont systemFontOfSize:15 weight:UIFontWeightMedium];
        cell.detailTextLabel.font = [UIFont systemFontOfSize:13 weight:UIFontWeightRegular];
        cell.detailTextLabel.textColor = [XTheme textSecondary];
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
    }
    cell.accessoryView = nil;

    if (indexPath.section == 0) {
        if (indexPath.row == 0) {
            cell.textLabel.text = NSLocalizedString(@"account.key", nil);
            cell.detailTextLabel.text = [XInjectionService shared].accessKey
                ?: NSLocalizedString(@"account.key.empty", nil);
            cell.detailTextLabel.textColor = [XInjectionService shared].accessKey
                ? [XTheme accent] : [XTheme textSecondary];
            cell.accessoryView = [[UIImageView alloc] initWithImage:
                [UIImage systemImageNamed:@"chevron.right"]];
            cell.accessoryView.tintColor = [XTheme textSecondary];
            cell.selectionStyle = UITableViewCellSelectionStyleDefault;
        } else {
            cell.textLabel.text = NSLocalizedString(@"account.deviceid", nil);
            cell.detailTextLabel.text = [XInjectionService shared].deviceId;
        }
    } else {
        cell.textLabel.text = @"External iOS";
        cell.detailTextLabel.text = NSLocalizedString(@"account.credits", nil);
        cell.detailTextLabel.textColor = [XTheme textSecondary];
    }
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (indexPath.section == 0 && indexPath.row == 0) {
        UIAlertController *alert = [UIAlertController
            alertControllerWithTitle:NSLocalizedString(@"account.key", nil)
                             message:NSLocalizedString(@"account.key.hint", nil)
                      preferredStyle:UIAlertControllerStyleAlert];
        [alert addTextFieldWithConfigurationHandler:^(UITextField *textField) {
            textField.placeholder = @"EXTERNAL-XXXX-XXXX";
            textField.text = [XInjectionService shared].accessKey ?: @"";
            textField.autocapitalizationType = UITextAutocapitalizationTypeAllCharacters;
        }];
        [alert addAction:[UIAlertAction actionWithTitle:NSLocalizedString(@"button.close", nil)
                                                  style:UIAlertActionStyleCancel
                                                handler:nil]];
        [alert addAction:[UIAlertAction actionWithTitle:NSLocalizedString(@"button.save", nil)
                                                  style:UIAlertActionStyleDefault
                                                handler:^(UIAlertAction *action) {
            NSString *key = alert.textFields.firstObject.text ?: @"";
            [[XInjectionService shared] setAccessKey:key];
            [self.tableView reloadData];
        }]];
        [self presentViewController:alert animated:YES completion:nil];
    }
}

@end
