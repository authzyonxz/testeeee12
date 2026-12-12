#import <UIKit/UIKit.h>

extern UIViewController *ExternalRoot(void);

@interface ExternalDelegate : UIResponder <UIApplicationDelegate>
@property(nonatomic, strong) UIWindow *window;
@end

@implementation ExternalDelegate
- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)options {
    self.window = [[UIWindow alloc] initWithFrame:UIScreen.mainScreen.bounds];
    self.window.overrideUserInterfaceStyle = UIUserInterfaceStyleLight;
    self.window.backgroundColor = UIColor.whiteColor;
    self.window.tintColor = [UIColor colorWithWhite:0.12 alpha:1.0];
    self.window.rootViewController = ExternalRoot();
    [self.window makeKeyAndVisible];
    return YES;
}
@end

int main(int argc, char *argv[]) {
    @autoreleasepool {
        return UIApplicationMain(argc, argv, nil, NSStringFromClass(ExternalDelegate.class));
    }
}
