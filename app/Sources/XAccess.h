#import <Foundation/Foundation.h>

typedef NS_ENUM(NSInteger, XAccessBackend) {
    XAccessBackendUnsupported,
    XAccessBackendKernel,     // iOS 17.0–18.7.1 (ativação manual)
    XAccessBackendBadQuery,   // iOS 26.0–26.6.1
    XAccessBackendWorseQuery, // iOS 26.7–27.2.1 (+27.3b1 experimental)
};

@interface XAccess : NSObject

/// Backend selecionado para o iOS atual (matriz 3106).
+ (XAccessBackend)backend;

/// Nome de exibição do backend ("kernel"/"bad_query"/"worse_query").
+ (NSString *)backendName;

/// iOS atual é compatível (matriz 17–27)?
+ (BOOL)isIOSCompatible;

/// worse_query exige App Group; retorna YES se ausente (iOS 26.7+/27).
+ (BOOL)missingRequiredAppGroup;

/// Preparação única no launch (ex.: worse_query_recover).
+ (void)prepare;

/// Ativa o acesso (kernel manual para iOS 17/18; no-op nos demais).
+ (BOOL)activateAccess;

/// Sandbox grant de um caminho (retorna handle >= 0; negativo = erro).
+ (int64_t)grantPath:(NSString *)path;

/// Libera um handle.
+ (void)releaseHandle:(int64_t)handle;

/// Caminho do container de dados de um bundle id (via MobileContainerManager).
+ (NSString *)containerPathForBundleId:(NSString *)bundleId;

@end
