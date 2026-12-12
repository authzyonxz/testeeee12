#import <UIKit/UIKit.h>

/// Tema dark do External iOS (cores, gradientes e aparência global).
@interface XTheme : NSObject

+ (UIColor *)background;      // #0B0D12
+ (UIColor *)card;            // #151923
+ (UIColor *)cardSoft;        // #1C2130
+ (UIColor *)accent;          // #7C5CFF
+ (UIColor *)accentSoft;      // #9D86FF
+ (UIColor *)success;         // #31C48D
+ (UIColor *)danger;          // #E24C4C
+ (UIColor *)textPrimary;     // #E8ECF4
+ (UIColor *)textSecondary;   // #8B93A7
+ (UIColor *)line;            // #232A39

+ (CAGradientLayer *)gradientFrom:(UIColor *)from
                               to:(UIColor *)to
                             frame:(CGRect)frame;

+ (void)applyAppearance;

@end
