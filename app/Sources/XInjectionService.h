#import <Foundation/Foundation.h>

@class XGameInfo;

/// Orquestra baixar → validar → substituir (com backup) → restaurar.
@interface XInjectionService : NSObject

+ (instancetype)shared;

- (NSString *)deviceId;              // UUID persistido
- (NSString *)accessKey;             // key salva (nil se não configurada)
- (void)setAccessKey:(NSString *)key;

- (BOOL)isAppliedForFunction:(NSString *)functionId;
- (void)markApplied:(NSString *)functionId applied:(BOOL)applied;

/// Liga: baixa e substitui o arquivo no container do jogo.
- (void)applyFunction:(NSString *)functionId
                 game:(XGameInfo *)game
           completion:(void (^)(NSError *error))completion;

/// Desliga: restaura o original do backup.
- (void)restoreFunction:(NSString *)functionId
                   game:(XGameInfo *)game
             completion:(void (^)(NSError *error))completion;

@end
