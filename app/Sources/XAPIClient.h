#import <Foundation/Foundation.h>

/// Cliente da API do backend (SPEC §5). A URL base é configurável:
/// NSUserDefaults "external_base_url" (padrão https://externalios.example.com).
@interface XAPIClient : NSObject

+ (instancetype)shared;

- (NSString *)baseURL;

/// POST /api/device/register  {device_id, ios_version, ios_build, key}
- (void)registerDevice:(NSString *)deviceId
            iosVersion:(NSString *)iosVersion
              iosBuild:(NSString *)iosBuild
                   key:(NSString *)key
            completion:(void (^)(NSDictionary *result, NSError *error))completion;

/// GET /api/catalog?game=&device_id=  → lista de funções ativas.
- (void)fetchCatalogForGame:(NSString *)game
                   deviceId:(NSString *)deviceId
                 completion:(void (^)(NSArray *functions, NSError *error))completion;

/// GET /api/package/{id}?device_id=  → dados + sha256 + target_filename.
- (void)downloadPackage:(NSString *)functionId
               deviceId:(NSString *)deviceId
             completion:(void (^)(NSData *data, NSString *sha256,
                                  NSString *targetFilename, NSError *error))completion;

@end
