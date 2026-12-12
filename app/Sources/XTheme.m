#import "XTheme.h"

static UIColor *Hex(NSInteger hex, CGFloat alpha) {
    return [UIColor colorWithRed:((hex >> 16) & 0xFF) / 255.0
                           green:((hex >> 8) & 0xFF) / 255.0
                            blue:(hex & 0xFF) / 255.0
                           alpha:alpha];
}

@implementation XTheme

// Tema CLARO (branco)
+ (UIColor *)background   { return Hex(0xF2F4F8, 1.0); } // quase branco
+ (UIColor *)card         { return Hex(0xFFFFFF, 1.0); } // branco
+ (UIColor *)cardSoft     { return Hex(0xF7F8FB, 1.0); }
+ (UIColor *)accent       { return Hex(0x6D4DFF, 1.0); } // roxo
+ (UIColor *)accentSoft   { return Hex(0x8A6BFF, 1.0); }
+ (UIColor *)success      { return Hex(0x16A34A, 1.0); } // verde
+ (UIColor *)danger       { return Hex(0xDC2626, 1.0); } // vermelho
+ (UIColor *)textPrimary  { return Hex(0x111827, 1.0); } // quase preto
+ (UIColor *)textSecondary{ return Hex(0x6B7280, 1.0); } // cinza
+ (UIColor *)line         { return Hex(0xE5E7EB, 1.0); } // borda clara

+ (CAGradientLayer *)gradientFrom:(UIColor *)from
                               to:(UIColor *)to
                             frame:(CGRect)frame {
    CAGradientLayer *layer = [CAGradientLayer layer];
    layer.colors = @[ (id)from.CGColor, (id)to.CGColor ];
    layer.startPoint = CGPointMake(0, 0);
    layer.endPoint = CGPointMake(1, 1);
    layer.frame = frame;
    return layer;
}

+ (void)applyAppearance {
    if (@available(iOS 13.0, *)) {
        UINavigationBarAppearance *nav = [[UINavigationBarAppearance alloc] init];
        [nav configureWithOpaqueBackground];
        nav.backgroundColor = [self background];
        nav.titleTextAttributes = @{ NSForegroundColorAttributeName : [self textPrimary] };
        nav.largeTitleTextAttributes = @{ NSForegroundColorAttributeName : [self textPrimary] };
        nav.shadowColor = [UIColor clearColor];
        [UINavigationBar appearance].standardAppearance = nav;
        [UINavigationBar appearance].scrollEdgeAppearance = nav;
        [UINavigationBar appearance].tintColor = [self accent];

        UITabBarAppearance *tab = [[UITabBarAppearance alloc] init];
        [tab configureWithOpaqueBackground];
        tab.backgroundColor = [self card];
        tab.shadowColor = [UIColor clearColor];
        [UITabBar appearance].standardAppearance = tab;
        [UITabBar appearance].scrollEdgeAppearance = tab;
        [UITabBar appearance].tintColor = [self accent];
        [UITabBar appearance].unselectedItemTintColor = [self textSecondary];
    }
    [UITableView appearance].backgroundColor = [self background];
    [UITableViewCell appearance].backgroundColor = [self card];
}

@end
