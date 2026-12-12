#import "AccountViewController.h"
#import "XAccess.h"
#import "XInjectionService.h"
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

@implementation AccountViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = NSLocalizedString(@"tab.account", nil);
    [UIDevice currentDevice].batteryMonitoringEnabled = YES;
    self.tableView.backgroundColor = [UIColor colorWithRed:0x0B / 255.0
                                                     green:0x0D / 255.0
                                                      blue:0x12 / 255.0 alpha:1.0];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return 3;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    switch (section) {
        case 0: return 3; // bateria / iOS / compatibilidade
        case 1: return 2; // key de acesso / dispositivo
        case 2: return 1; // créditos
    }
    return 0;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    switch (section) {
        case 0: return NSLocalizedString(@"account.device", nil);
        case 1: return NSLocalizedString(@"account.access", nil);
        case 2: return NSLocalizedString(@"account.about", nil);
    }
    return @"";
}

- (UITableViewCell *)tableView:(UITableView *)tableView
         cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *const cellId = @"AccountCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:cellId];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1
                                      reuseIdentifier:cellId];
        cell.backgroundColor = [UIColor colorWithRed:0x15 / 255.0
                                               green:0x19 / 255.0
                                                blue:0x23 / 255.0 alpha:1.0];
        cell.textLabel.textColor = [UIColor whiteColor];
        cell.detailTextLabel.textColor = [UIColor lightGrayColor];
    }
    cell.accessoryView = nil;
    cell.selectionStyle = UITableViewCellSelectionStyleNone;

    if (indexPath.section == 0) {
        if (indexPath.row == 0) {
            cell.textLabel.text = NSLocalizedString(@"account.battery", nil);
            float level = [UIDevice currentDevice].batteryLevel;
            cell.detailTextLabel.text = level < 0
                ? NSLocalizedString(@"account.battery.unknown", nil)
                : [NSString stringWithFormat:@"%.0f%%", level * 100.0f];
        } else if (indexPath.row == 1) {
            cell.textLabel.text = NSLocalizedString(@"account.ios", nil);
            cell.detailTextLabel.text = [NSString stringWithFormat:@"%@ (%@)",
                [UIDevice currentDevice].systemVersion, OSBuildString()];
        } else {
            cell.textLabel.text = NSLocalizedString(@"account.compatible", nil);
            BOOL compatible = [XAccess isIOSCompatible];
            cell.detailTextLabel.text = NSLocalizedString(
                compatible ? @"account.compatible.yes" : @"account.compatible.no", nil);
            cell.detailTextLabel.textColor = compatible
                ? [UIColor colorWithRed:0x31 / 255.0 green:0xC4 / 255.0 blue:0x8D / 255.0 alpha:1.0]
                : [UIColor colorWithRed:0xE2 / 255.0 green:0x4C / 255.0 blue:0x4C / 255.0 alpha:1.0];
        }
    } else if (indexPath.section == 1) {
        if (indexPath.row == 0) {
            cell.textLabel.text = NSLocalizedString(@"account.key", nil);
            cell.detailTextLabel.text = [XInjectionService shared].accessKey
                ?: NSLocalizedString(@"account.key.empty", nil);
        } else {
            cell.textLabel.text = NSLocalizedString(@"account.deviceid", nil);
            cell.detailTextLabel.text = [XInjectionService shared].deviceId;
        }
    } else {
        cell.textLabel.text = @"External iOS";
        cell.detailTextLabel.text = NSLocalizedString(@"account.credits", nil);
        cell.textLabel.textAlignment = NSTextAlignmentCenter;
    }
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    if (indexPath.section == 1 && indexPath.row == 0) {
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
