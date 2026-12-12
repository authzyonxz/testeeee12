#import <Foundation/Foundation.h>

/// Jogos suportados (bundle ids reais).
FOUNDATION_EXPORT NSString *const XGameFF;
FOUNDATION_EXPORT NSString *const XGameMax;

/// IDs internos únicos das funções (SPEC §2).
FOUNDATION_EXPORT NSString *const XFuncFFHSAlto;
FOUNDATION_EXPORT NSString *const XFuncFFHSPescoco;
FOUNDATION_EXPORT NSString *const XFuncFFHSPeito;
FOUNDATION_EXPORT NSString *const XFuncMaxHSAlto;
FOUNDATION_EXPORT NSString *const XFuncMaxHSPescoco;
FOUNDATION_EXPORT NSString *const XFuncMaxHSPeito;

@interface XGameInfo : NSObject
@property (nonatomic, copy, readonly) NSString *gameId;      // "ff" | "max"
@property (nonatomic, copy, readonly) NSString *bundleId;    // bundle do jogo
@property (nonatomic, copy, readonly) NSString *displayKey;  // chave de localização
@property (nonatomic, copy, readonly) NSArray<NSString *> *functionIds;
+ (NSArray<XGameInfo *> *)allGames;
+ (XGameInfo *)gameWithId:(NSString *)gameId;
@end

@interface XFunctionInfo : NSObject
@property (nonatomic, copy) NSString *functionId;   // ex.: ff:hs_alto
@property (nonatomic, copy) NSString *name;         // nome localizado
@property (nonatomic) NSInteger version;
@property (nonatomic, copy) NSString *sha256;
@property (nonatomic, copy) NSString *targetFilename;
@end
