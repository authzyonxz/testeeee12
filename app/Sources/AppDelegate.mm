#import "AppDelegate.h"
#import "HomeViewController.h"
#import "AccountViewController.h"
#import "XAccess.h"
#import "XTheme.h"

@implementation AppDelegate

- (BOOL)application:(UIApplication *)application
    didFinishLaunchingWithOptions:(NSDictionary *)launchOptions {
    [XTheme applyAppearance];
    self.window = [[UIWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];
    self.window.backgroundColor = [XTheme background];

    HomeViewController *home = [[HomeViewController alloc] init];
    AccountViewController *account = [[AccountViewController alloc] init];

    UINavigationController *homeNav =
        [[UINavigationController alloc] initWithRootViewController:home];
    UINavigationController *accountNav =
        [[UINavigationController alloc] initWithRootViewController:account];

    if (@available(iOS 13.0, *)) {
        homeNav.tabBarItem = [[UITabBarItem alloc]
            initWithTitle:NSLocalizedString(@"tab.home", nil)
                    image:[UIImage systemImageNamed:@"house.fill"]
            selectedImage:[UIImage systemImageNamed:@"house.fill"]];
        accountNav.tabBarItem = [[UITabBarItem alloc]
            initWithTitle:NSLocalizedString(@"tab.account", nil)
                    image:[UIImage systemImageNamed:@"person.crop.circle"]
            selectedImage:[UIImage systemImageNamed:@"person.crop.circle.fill"]];
    }

    UITabBarController *tabs = [[UITabBarController alloc] init];
    tabs.viewControllers = @[ homeNav, accountNav ];

    self.window.rootViewController = tabs;
    [self.window makeKeyAndVisible];

    // Acesso (iOS 26.7+/27: worse_query precisa de App Group na assinatura).
    [XAccess prepare];
    return YES;
}

@end
