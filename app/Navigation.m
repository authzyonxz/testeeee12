#import "Navigation.h"

@interface EXTabFade : NSObject <UIViewControllerAnimatedTransitioning>
@end

@implementation EXTabFade
- (NSTimeInterval)transitionDuration:(id<UIViewControllerContextTransitioning>)context {
    return context.isAnimated && !UIAccessibilityIsReduceMotionEnabled() ? 0.18 : 0;
}

- (void)animateTransition:(id<UIViewControllerContextTransitioning>)context {
    UIViewController *destination = [context viewControllerForKey:UITransitionContextToViewControllerKey];
    UIView *incoming = [context viewForKey:UITransitionContextToViewKey];
    if (!destination || !incoming) {
        [context completeTransition:NO];
        return;
    }

    CGFloat originalAlpha = incoming.alpha;
    incoming.frame = [context finalFrameForViewController:destination];
    [context.containerView addSubview:incoming];

    NSTimeInterval duration = [self transitionDuration:context];
    void (^finish)(void) = ^{
        BOOL cancelled = context.transitionWasCancelled;
        if (cancelled) [incoming removeFromSuperview];
        incoming.alpha = originalAlpha;
        [context completeTransition:!cancelled];
    };
    if (duration == 0) {
        finish();
        return;
    }

    incoming.alpha = 0;
    [UIView animateWithDuration:duration delay:0 options:UIViewAnimationOptionCurveEaseInOut animations:^{
        incoming.alpha = originalAlpha;
    } completion:^(BOOL finished) {
        finish();
    }];
}
@end

@interface EXTabController : UITabBarController <UITabBarControllerDelegate>
@end

@implementation EXTabController
- (id<UIViewControllerAnimatedTransitioning>)tabBarController:(UITabBarController *)controller
           animationControllerForTransitionFromViewController:(UIViewController *)from
                                             toViewController:(UIViewController *)to {
    return from == to ? nil : [EXTabFade new];
}
@end

UITabBarController *EXCreateTabController(void) {
    EXTabController *controller = [EXTabController new];
    controller.delegate = controller;
    controller.view.backgroundColor = UIColor.whiteColor;
    return controller;
}
