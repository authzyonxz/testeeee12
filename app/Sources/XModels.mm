#import "XModels.h"

NSString *const XGameFF = @"ff";
NSString *const XGameMax = @"max";

NSString *const XFuncFFHSAlto = @"ff:hs_alto";
NSString *const XFuncFFHSPescoco = @"ff:hs_pescoco";
NSString *const XFuncFFHSPeito = @"ff:hs_peito";
NSString *const XFuncMaxHSAlto = @"max:hs_alto";
NSString *const XFuncMaxHSPescoco = @"max:hs_pescoco";
NSString *const XFuncMaxHSPeito = @"max:hs_peito";

@implementation XGameInfo

- (instancetype)initWithGameId:(NSString *)gameId
                      bundleId:(NSString *)bundleId
                    displayKey:(NSString *)displayKey
                   functionIds:(NSArray<NSString *> *)functionIds {
    if ((self = [super init])) {
        _gameId = [gameId copy];
        _bundleId = [bundleId copy];
        _displayKey = [displayKey copy];
        _functionIds = [functionIds copy];
    }
    return self;
}

+ (NSArray<XGameInfo *> *)allGames {
    static NSArray<XGameInfo *> *games;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        games = @[
            [[XGameInfo alloc] initWithGameId:XGameFF
                                     bundleId:@"com.dts.freefireth"
                                   displayKey:@"game.ff"
                                  functionIds:@[ XFuncFFHSAlto, XFuncFFHSPescoco, XFuncFFHSPeito ]],
            [[XGameInfo alloc] initWithGameId:XGameMax
                                     bundleId:@"com.dts.freefiremax"
                                   displayKey:@"game.max"
                                  functionIds:@[ XFuncMaxHSAlto, XFuncMaxHSPescoco, XFuncMaxHSPeito ]],
        ];
    });
    return games;
}

+ (XGameInfo *)gameWithId:(NSString *)gameId {
    for (XGameInfo *game in [self allGames]) {
        if ([game.gameId isEqualToString:gameId]) {
            return game;
        }
    }
    return nil;
}

@end
