#import "HomeViewController.h"
#import "XAccess.h"
#import "XError.h"
#import "XInjectionService.h"
#import "XModels.h"
#import "XTheme.h"

static NSArray<NSString *> *FunctionSymbols(void) {
    // HS Alto / HS Pescoço+Antena / HS Peito
    return @[ @"scope", @"figure.archery", @"heart.fill" ];
}

static UIColor *HexAccent2(void);

@interface XFunctionCell : UITableViewCell
@property (nonatomic, strong) UIView *cardView;
@property (nonatomic, strong) UIView *iconCircle;
@property (nonatomic, strong) UIImageView *iconView;
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, strong) UILabel *subtitleLabel;
@property (nonatomic, strong) UISwitch *toggle;
@property (nonatomic, strong) UIActivityIndicatorView *spinner;
@end

@implementation XFunctionCell

- (instancetype)initWithStyle:(UITableViewCellStyle)style
              reuseIdentifier:(NSString *)reuseIdentifier {
    if ((self = [super initWithStyle:style reuseIdentifier:reuseIdentifier])) {
        self.backgroundColor = [UIColor clearColor];
        self.selectionStyle = UITableViewCellSelectionStyleNone;

        self.cardView = [[UIView alloc] init];
        self.cardView.backgroundColor = [XTheme card];
        self.cardView.layer.cornerRadius = 18;
        self.cardView.layer.cornerCurve = kCACornerCurveContinuous;
        self.cardView.layer.borderWidth = 1;
        self.cardView.layer.borderColor = [XTheme line].CGColor;
        [self.contentView addSubview:self.cardView];

        self.iconCircle = [[UIView alloc] init];
        self.iconCircle.layer.cornerRadius = 21;
        self.iconCircle.clipsToBounds = YES;
        [self.cardView addSubview:self.iconCircle];

        self.iconView = [[UIImageView alloc] init];
        self.iconView.contentMode = UIViewContentModeScaleAspectFit;
        self.iconView.tintColor = [UIColor whiteColor];
        [self.iconCircle addSubview:self.iconView];

        self.titleLabel = [[UILabel alloc] init];
        self.titleLabel.font = [UIFont systemFontOfSize:16 weight:UIFontWeightSemibold];
        self.titleLabel.textColor = [XTheme textPrimary];
        [self.cardView addSubview:self.titleLabel];

        self.subtitleLabel = [[UILabel alloc] init];
        self.subtitleLabel.font = [UIFont systemFontOfSize:11 weight:UIFontWeightMedium];
        self.subtitleLabel.textColor = [XTheme textSecondary];
        [self.cardView addSubview:self.subtitleLabel];

        self.toggle = [[UISwitch alloc] init];
        self.toggle.onTintColor = [XTheme accent];
        [self.cardView addSubview:self.toggle];

        self.spinner = [[UIActivityIndicatorView alloc]
            initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleMedium];
        self.spinner.color = [XTheme accentSoft];
        self.spinner.hidesWhenStopped = YES;
        [self.cardView addSubview:self.spinner];

        for (UIView *v in @[ self.cardView, self.iconCircle, self.iconView,
                             self.titleLabel, self.subtitleLabel,
                             self.toggle, self.spinner ]) {
            v.translatesAutoresizingMaskIntoConstraints = NO;
        }
        [NSLayoutConstraint activateConstraints:@[
            [self.cardView.topAnchor constraintEqualToAnchor:self.contentView.topAnchor constant:6],
            [self.cardView.bottomAnchor constraintEqualToAnchor:self.contentView.bottomAnchor constant:-6],
            [self.cardView.leadingAnchor constraintEqualToAnchor:self.contentView.leadingAnchor constant:16],
            [self.cardView.trailingAnchor constraintEqualToAnchor:self.contentView.trailingAnchor constant:-16],

            [self.iconCircle.leadingAnchor constraintEqualToAnchor:self.cardView.leadingAnchor constant:14],
            [self.iconCircle.centerYAnchor constraintEqualToAnchor:self.cardView.centerYAnchor],
            [self.iconCircle.widthAnchor constraintEqualToConstant:42],
            [self.iconCircle.heightAnchor constraintEqualToConstant:42],

            [self.iconView.centerXAnchor constraintEqualToAnchor:self.iconCircle.centerXAnchor],
            [self.iconView.centerYAnchor constraintEqualToAnchor:self.iconCircle.centerYAnchor],
            [self.iconView.widthAnchor constraintEqualToConstant:22],
            [self.iconView.heightAnchor constraintEqualToConstant:22],

            [self.titleLabel.leadingAnchor constraintEqualToAnchor:self.iconCircle.trailingAnchor constant:12],
            [self.titleLabel.topAnchor constraintEqualToAnchor:self.cardView.topAnchor constant:16],

            [self.subtitleLabel.leadingAnchor constraintEqualToAnchor:self.titleLabel.leadingAnchor],
            [self.subtitleLabel.topAnchor constraintEqualToAnchor:self.titleLabel.bottomAnchor constant:3],

            [self.toggle.trailingAnchor constraintEqualToAnchor:self.cardView.trailingAnchor constant:-14],
            [self.toggle.centerYAnchor constraintEqualToAnchor:self.cardView.centerYAnchor],

            [self.spinner.trailingAnchor constraintEqualToAnchor:self.cardView.trailingAnchor constant:-16],
            [self.spinner.centerYAnchor constraintEqualToAnchor:self.cardView.centerYAnchor],
        ]];
    }
    return self;
}

@end

@interface HomeViewController ()
@property (nonatomic, strong) UISegmentedControl *gamePicker;
@property (nonatomic, strong) XGameInfo *currentGame;
@property (nonatomic, strong) NSMutableSet *busyFunctions;
@end

@implementation HomeViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"External iOS";
    self.navigationController.navigationBar.prefersLargeTitles = YES;
    self.navigationItem.largeTitleDisplayMode = UINavigationItemLargeTitleDisplayModeAlways;
    self.busyFunctions = [NSMutableSet set];
    self.currentGame = [XGameInfo allGames].firstObject;

    self.view.backgroundColor = [XTheme background];
    self.tableView.backgroundColor = [XTheme background];
    self.tableView.separatorStyle = UITableViewCellSeparatorStyleNone;
    self.tableView.contentInset = UIEdgeInsetsMake(8, 0, 16, 0);

    self.gamePicker = [[UISegmentedControl alloc]
        initWithItems:@[ NSLocalizedString(@"game.ff", nil),
                         NSLocalizedString(@"game.max", nil) ]];
    self.gamePicker.selectedSegmentIndex = 0;
    self.gamePicker.selectedSegmentTintColor = [XTheme accent];
    [self.gamePicker setTitleTextAttributes:
        @{ NSForegroundColorAttributeName : [UIColor whiteColor],
           NSFontAttributeName : [UIFont systemFontOfSize:13 weight:UIFontWeightSemibold] }
        forState:UIControlStateSelected];
    [self.gamePicker setTitleTextAttributes:
        @{ NSForegroundColorAttributeName : [XTheme textSecondary],
           NSFontAttributeName : [UIFont systemFontOfSize:13 weight:UIFontWeightSemibold] }
        forState:UIControlStateNormal];
    [self.gamePicker addTarget:self
                        action:@selector(gameChanged:)
              forControlEvents:UIControlEventValueChanged];

    UIView *header = [[UIView alloc] initWithFrame:CGRectMake(0, 0,
        self.view.bounds.size.width, 108)];
    UILabel *slogan = [[UILabel alloc] initWithFrame:CGRectMake(18, 6,
        self.view.bounds.size.width - 36, 20)];
    slogan.text = NSLocalizedString(@"home.slogan", nil);
    slogan.font = [UIFont systemFontOfSize:13 weight:UIFontWeightMedium];
    slogan.textColor = [XTheme textSecondary];
    [header addSubview:slogan];
    self.gamePicker.frame = CGRectMake(16, 36,
        self.view.bounds.size.width - 32, 40);
    [header addSubview:self.gamePicker];
    self.tableView.tableHeaderView = header;

    if ([XAccess backend] == XAccessBackendKernel) {
        self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc]
            initWithTitle:NSLocalizedString(@"access.activate", nil)
                    style:UIBarButtonItemStylePlain
                   target:self
                   action:@selector(activateAccessTapped)];
    }
}

- (void)gameChanged:(UISegmentedControl *)sender {
    self.currentGame = [XGameInfo allGames][(NSUInteger)sender.selectedSegmentIndex];
    [self.tableView reloadData];
}

- (void)activateAccessTapped {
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
    XFunctionCell *cell = [tableView dequeueReusableCellWithIdentifier:cellId];
    if (!cell) {
        cell = [[XFunctionCell alloc] initWithStyle:UITableViewCellStyleDefault
                                    reuseIdentifier:cellId];
    }
    NSString *functionId = self.currentGame.functionIds[(NSUInteger)indexPath.row];
    NSString *code = [functionId substringFromIndex:3];
    cell.titleLabel.text = NSLocalizedString([@"func." stringByAppendingString:code], nil);
    cell.subtitleLabel.text = functionId;

    NSArray<NSString *> *symbols = FunctionSymbols();
    NSString *symbolName = symbols[(NSUInteger)indexPath.row % symbols.count];
    if (@available(iOS 13.0, *)) {
        cell.iconView.image = [[UIImage systemImageNamed:symbolName]
            imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
    }
    cell.iconCircle.layer.sublayers = nil;
    [cell.iconCircle.layer addSublayer:
        [XTheme gradientFrom:[XTheme accent]
                          to:HexAccent2()
                       frame:CGRectMake(0, 0, 42, 42)]];

    BOOL busy = [self.busyFunctions containsObject:functionId];
    cell.toggle.on = [[XInjectionService shared] isAppliedForFunction:functionId];
    cell.toggle.enabled = !busy;
    cell.toggle.hidden = busy;
    if (busy) {
        [cell.spinner startAnimating];
    } else {
        [cell.spinner stopAnimating];
    }
    cell.toggle.tag = indexPath.row;
    [cell.toggle removeTarget:self
                       action:@selector(toggleChanged:)
             forControlEvents:UIControlEventValueChanged];
    [cell.toggle addTarget:self
                    action:@selector(toggleChanged:)
          forControlEvents:UIControlEventValueChanged];
    return cell;
}

static UIColor *HexAccent2(void) {
    return [UIColor colorWithRed:0x5A / 255.0 green:0x3D / 255.0 blue:0xD6 / 255.0 alpha:1.0];
}

- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath {
    return 92;
}

- (void)toggleChanged:(UISwitch *)sender {
    NSString *functionId = self.currentGame.functionIds[(NSUInteger)sender.tag];
    BOOL turnOn = sender.on;
    XGameInfo *game = self.currentGame;
    [self.busyFunctions addObject:functionId];
    [self.tableView reloadData];

    void (^finish)(NSError *) = ^(NSError *error) {
        [self.busyFunctions removeObject:functionId];
        [self.tableView reloadData];
        if (!error && turnOn) {
            [self showAlertWithTitle:NSLocalizedString(@"alert.injected.title", nil)
                             message:NSLocalizedString(@"alert.injected.message", nil)];
        } else if (!error) {
            [self showAlertWithTitle:NSLocalizedString(@"alert.disabled.title", nil)
                             message:NSLocalizedString(@"alert.disabled.message", nil)];
        } else {
            [self showAlertWithTitle:NSLocalizedString(@"alert.error.title", nil)
                             message:error.localizedDescription];
        }
    };

    if (turnOn) {
        [[XInjectionService shared] applyFunction:functionId game:game completion:finish];
    } else {
        [[XInjectionService shared] restoreFunction:functionId game:game completion:finish];
    }
}

- (void)showAlertWithTitle:(NSString *)title message:(NSString *)message {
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
