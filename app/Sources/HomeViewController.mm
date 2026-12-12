#import "HomeViewController.h"
#import "XAccess.h"
#import "XError.h"
#import "XInjectionService.h"
#import "XModels.h"

@interface HomeViewController ()
@property (nonatomic, strong) UISegmentedControl *gamePicker;
@property (nonatomic, strong) XGameInfo *currentGame;
@property (nonatomic, strong) NSMutableSet *busyFunctions;
@end

@implementation HomeViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = NSLocalizedString(@"tab.home", nil);
    self.busyFunctions = [NSMutableSet set];
    self.currentGame = [XGameInfo allGames].firstObject;

    self.gamePicker = [[UISegmentedControl alloc]
        initWithItems:@[ NSLocalizedString(@"game.ff", nil),
                         NSLocalizedString(@"game.max", nil) ]];
    self.gamePicker.selectedSegmentIndex = 0;
    [self.gamePicker addTarget:self
                        action:@selector(gameChanged:)
              forControlEvents:UIControlEventValueChanged];
    self.navigationItem.titleView = self.gamePicker;

    if ([XAccess backend] == XAccessBackendKernel) {
        self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc]
            initWithTitle:NSLocalizedString(@"access.activate", nil)
                    style:UIBarButtonItemStylePlain
                   target:self
                   action:@selector(activateAccessTapped)];
    }

    self.tableView.backgroundColor = [UIColor colorWithRed:0x0B / 255.0
                                                     green:0x0D / 255.0
                                                      blue:0x12 / 255.0 alpha:1.0];
}

- (void)gameChanged:(UISegmentedControl *)sender {
    self.currentGame = [XGameInfo allGames][(NSUInteger)sender.selectedSegmentIndex];
    [self.tableView reloadData];
}

- (void)activateAccessTapped {
    // Cadeia kernel é pesada (10–30s) — roda em background.
    UIActivityIndicatorView *spinner = [[UIActivityIndicatorView alloc]
        initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleMedium];
    [spinner startAnimating];
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc]
        initWithCustomView:spinner];
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        BOOL ok = [XAccess activateAccess];
        dispatch_async(dispatch_get_main_queue(), ^{
            self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc]
                initWithTitle:NSLocalizedString(@"access.activate", nil)
                        style:UIBarButtonItemStylePlain
                       target:self
                       action:@selector(activateAccessTapped)];
            [self showAlertWithTitle:NSLocalizedString(@"access.title", nil)
                             message:NSLocalizedString(ok ? @"access.ok" : @"access.failed", nil)];
        });
    });
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return (NSInteger)self.currentGame.functionIds.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView
         cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *const cellId = @"FunctionCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:cellId];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle
                                      reuseIdentifier:cellId];
        cell.backgroundColor = [UIColor colorWithRed:0x15 / 255.0
                                               green:0x19 / 255.0
                                                blue:0x23 / 255.0 alpha:1.0];
        cell.textLabel.textColor = [UIColor whiteColor];
        cell.detailTextLabel.textColor = [UIColor lightGrayColor];

        UISwitch *toggle = [[UISwitch alloc] init];
        [toggle addTarget:self
                   action:@selector(toggleChanged:)
         forControlEvents:UIControlEventValueChanged];
        cell.accessoryView = toggle;
    }
    NSString *functionId = self.currentGame.functionIds[(NSUInteger)indexPath.row];
    cell.textLabel.text = NSLocalizedString([@"func." stringByAppendingString:
                                             [functionId substringFromIndex:3]], nil);
    cell.detailTextLabel.text = functionId;
    UISwitch *toggle = (UISwitch *)cell.accessoryView;
    toggle.on = [[XInjectionService shared] isAppliedForFunction:functionId];
    toggle.enabled = ![self.busyFunctions containsObject:functionId];
    return cell;
}

- (void)toggleChanged:(UISwitch *)sender {
    NSIndexPath *indexPath = [self.tableView indexPathForCell:
                              (UITableViewCell *)sender.superview];
    if (!indexPath) {
        // célula fora da tabela; ignora
        return;
    }
    NSString *functionId = self.currentGame.functionIds[(NSUInteger)indexPath.row];
    BOOL turnOn = sender.on;
    XGameInfo *game = self.currentGame;
    [self.busyFunctions addObject:functionId];
    [self.tableView reloadData];

    void (^finish)(NSError *) = ^(NSError *error) {
        [self.busyFunctions removeObject:functionId];
        [self.tableView reloadData];
        if (!error && turnOn) {
            [self showAlertWithTitle:NSLocalizedString(@"alert.injected.title", nil)
                             message:NSLocalizedString(@"alert.injected.message", nil)
                          isSuccess:YES];
        } else if (!error) {
            [self showAlertWithTitle:NSLocalizedString(@"alert.disabled.title", nil)
                             message:NSLocalizedString(@"alert.disabled.message", nil)
                          isSuccess:YES];
        } else {
            [self showAlertWithTitle:NSLocalizedString(@"alert.error.title", nil)
                             message:error.localizedDescription
                          isSuccess:NO];
            // reverte o switch
            sender.on = !turnOn;
        }
    };

    if (turnOn) {
        [[XInjectionService shared] applyFunction:functionId game:game completion:finish];
    } else {
        [[XInjectionService shared] restoreFunction:functionId game:game completion:finish];
    }
}

- (void)showAlertWithTitle:(NSString *)title message:(NSString *)message {
    [self showAlertWithTitle:title message:message isSuccess:YES];
}

- (void)showAlertWithTitle:(NSString *)title
                   message:(NSString *)message
                isSuccess:(BOOL)isSuccess {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:title
                                                                   message:message
                                                            preferredStyle:UIAlertControllerStyleAlert];
    UIAlertAction *close = [UIAlertAction actionWithTitle:NSLocalizedString(@"button.close", nil)
                                                    style:UIAlertActionStyleDefault
                                                  handler:nil];
    [alert addAction:close];
    [self presentViewController:alert animated:YES completion:nil];
}

@end
