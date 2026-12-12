#import "XInjectionService.h"
#import "XAPIClient.h"
#import "XAccess.h"
#import "XError.h"
#import "XModels.h"
#import <CommonCrypto/CommonDigest.h>
#import <UIKit/UIKit.h>

static NSString *Sha256Hex(NSData *data) {
    unsigned char digest[CC_SHA256_DIGEST_LENGTH];
    CC_SHA256(data.bytes, (CC_LONG)data.length, digest);
    NSMutableString *hex = [NSMutableString stringWithCapacity:64];
    for (int i = 0; i < CC_SHA256_DIGEST_LENGTH; i++) {
        [hex appendFormat:@"%02x", digest[i]];
    }
    return hex;
}

static NSString *DocumentsPath(void) {
    return NSSearchPathForDirectoriesInDomains(NSDocumentDirectory,
                                               NSUserDomainMask, YES).firstObject;
}

static NSString *BackupRoot(void) {
    return [DocumentsPath() stringByAppendingPathComponent:@"ExternaliOS/backups"];
}

/// Procura o arquivo (nome completo ou caminho relativo) dentro de `root`.
static NSString *FindTarget(NSString *root, NSString *target) {
    NSFileManager *fm = [NSFileManager defaultManager];
    if ([target containsString:@"/"]) {
        NSString *candidate = [root stringByAppendingPathComponent:target];
        if ([fm fileExistsAtPath:candidate]) {
            return candidate;
        }
    }
    __block NSString *found = nil;
    NSDirectoryEnumerator *enumerator = [fm enumeratorAtPath:root];
    for (NSString *relative in enumerator) {
        if ([[relative lastPathComponent] isEqualToString:[target lastPathComponent]]) {
            found = [root stringByAppendingPathComponent:relative];
            break;
        }
    }
    return found;
}

@implementation XInjectionService

+ (instancetype)shared {
    static XInjectionService *instance;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{ instance = [[XInjectionService alloc] init]; });
    return instance;
}

- (NSString *)deviceId {
    NSString *saved = [[NSUserDefaults standardUserDefaults] stringForKey:@"external_device_id"];
    if (saved.length) {
        return saved;
    }
    NSString *fresh = [[NSUUID UUID] UUIDString];
    [[NSUserDefaults standardUserDefaults] setObject:fresh forKey:@"external_device_id"];
    return fresh;
}

- (NSString *)accessKey {
    return [[NSUserDefaults standardUserDefaults] stringForKey:@"external_access_key"];
}

- (void)setAccessKey:(NSString *)key {
    [[NSUserDefaults standardUserDefaults] setObject:key forKey:@"external_access_key"];
}

- (BOOL)isAppliedForFunction:(NSString *)functionId {
    return [[[NSUserDefaults standardUserDefaults]
             dictionaryForKey:@"external_applied"] objectForKey:functionId] != nil;
}

- (void)markApplied:(NSString *)functionId applied:(BOOL)applied {
    NSMutableDictionary *dict =
        [[[NSUserDefaults standardUserDefaults] dictionaryForKey:@"external_applied"]
         mutableCopy] ?: [NSMutableDictionary dictionary];
    if (applied) {
        dict[functionId] = @(YES);
    } else {
        [dict removeObjectForKey:functionId];
    }
    [[NSUserDefaults standardUserDefaults] setObject:dict forKey:@"external_applied"];
}

- (void)applyFunction:(NSString *)functionId
                 game:(XGameInfo *)game
           completion:(void (^)(NSError *error))completion {
    if (![XAccess isIOSCompatible]) {
        completion([XError errorWithCode:XErrorIncompatibleIOS]);
        return;
    }
    if ([XAccess missingRequiredAppGroup]) {
        completion([XError errorWithCode:XErrorAppGroupMissing]);
        return;
    }
    if ([XAccess backend] == XAccessBackendKernel && ![XAccess activateAccess]) {
        completion([XError errorWithCode:XErrorExploitFailed]);
        return;
    }
    NSString *key = [self accessKey];
    if (!key.length) {
        completion([XError errorWithCode:XErrorInvalidKey]);
        return;
    }
    UIDevice *device = [UIDevice currentDevice];
    [[XAPIClient shared] registerDevice:[self deviceId]
                             iosVersion:device.systemVersion
                               iosBuild:@"" // preenchido pelo Account no build real
                                    key:key
                             completion:^(NSDictionary *result, NSError *error) {
        if (error) { completion(error); return; }
        [self continueApply:functionId game:game completion:completion];
    }];
}

- (void)continueApply:(NSString *)functionId
                 game:(XGameInfo *)game
           completion:(void (^)(NSError *error))completion {
    [[XAPIClient shared] downloadPackage:functionId
                                deviceId:[self deviceId]
                              completion:^(NSData *data, NSString *sha256,
                                           NSString *targetFilename, NSError *error) {
        if (error) { completion(error); return; }
        if (![sha256.lowercaseString isEqualToString:Sha256Hex(data).lowercaseString]) {
            completion([XError errorWithCode:XErrorChecksumMismatch]);
            return;
        }
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
            NSError *injectError = [self injectData:data
                                            target:targetFilename
                                              game:game
                                         function:functionId];
            dispatch_async(dispatch_get_main_queue(), ^{
                if (!injectError) {
                    [self markApplied:functionId applied:YES];
                }
                completion(injectError);
            });
        });
    }];
}

- (NSError *)injectData:(NSData *)data
                 target:(NSString *)target
                   game:(XGameInfo *)game
              function:(NSString *)functionId {
    NSString *container = [XAccess containerPathForBundleId:game.bundleId];
    if (!container) {
        return [XError errorWithCode:XErrorAccessGrantFailed];
    }
    int64_t handle = [XAccess grantPath:container];
    if (handle < 0) {
        return [XError errorWithCode:XErrorAccessGrantFailed];
    }
    NSError *result = nil;
    NSFileManager *fm = [NSFileManager defaultManager];

    NSString *targetPath = FindTarget(container, target);
    if (!targetPath) {
        [XAccess releaseHandle:handle];
        return [XError errorWithCode:XErrorFileNotFoundInContainer];
    }

    NSString *ts = [NSString stringWithFormat:@"%lld",
                    (long long)[[NSDate date] timeIntervalSince1970]];
    NSString *backupDir = [[BackupRoot() stringByAppendingPathComponent:
                            [game.gameId stringByAppendingPathComponent:
                             functionId]] stringByAppendingPathComponent:ts];
    if (![fm createDirectoryAtPath:backupDir
        withIntermediateDirectories:YES attributes:nil error:nil]) {
        [XAccess releaseHandle:handle];
        return [XError errorWithCode:XErrorBackupFailed];
    }
    NSString *backupPath = [backupDir stringByAppendingPathComponent:
                            [target lastPathComponent]];
    if (![fm copyItemAtPath:targetPath toPath:backupPath error:nil]) {
        [XAccess releaseHandle:handle];
        return [XError errorWithCode:XErrorBackupFailed];
    }

    NSDictionary *attrs = [fm attributesOfItemAtPath:targetPath error:nil];
    if (![data writeToFile:targetPath atomically:YES] ||
        ![fm setAttributes:(attrs ?: @{}) ofItemAtPath:targetPath error:nil]) {
        // rollback do replace falho
        [fm removeItemAtPath:targetPath error:nil];
        [fm copyItemAtPath:backupPath toPath:targetPath error:nil];
        [XAccess releaseHandle:handle];
        return [XError errorWithCode:XErrorReplaceFailed];
    }

    [XAccess releaseHandle:handle];
    return result;
}

- (void)restoreFunction:(NSString *)functionId
                   game:(XGameInfo *)game
             completion:(void (^)(NSError *error))completion {
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSString *container = [XAccess containerPathForBundleId:game.bundleId];
        if (!container) {
            dispatch_async(dispatch_get_main_queue(), ^{
                completion([XError errorWithCode:XErrorAccessGrantFailed]);
            });
            return;
        }
        int64_t handle = [XAccess grantPath:container];
        if (handle < 0) {
            dispatch_async(dispatch_get_main_queue(), ^{
                completion([XError errorWithCode:XErrorAccessGrantFailed]);
            });
            return;
        }
        NSFileManager *fm = [NSFileManager defaultManager];
        NSString *root = [BackupRoot() stringByAppendingPathComponent:
                          [game.gameId stringByAppendingPathComponent:functionId]];
        NSArray *snapshots = [[fm contentsOfDirectoryAtPath:root error:nil]
                              sortedArrayUsingSelector:@selector(compare:)];
        NSString *latest = snapshots.lastObject;
        NSString *backupPath = nil;
        if (latest) {
            NSString *latestDir = [root stringByAppendingPathComponent:latest];
            NSString *file = [[fm contentsOfDirectoryAtPath:latestDir error:nil] firstObject];
            if (file) {
                backupPath = [latestDir stringByAppendingPathComponent:file];
            }
        }
        NSError *failure = nil;
        if (!backupPath) {
            failure = [XError errorWithCode:XErrorRestoreFailed];
        } else {
            NSString *target = FindTarget(container, [backupPath lastPathComponent]);
            if (!target ||
                ![fm removeItemAtPath:target error:nil] ||
                ![fm copyItemAtPath:backupPath toPath:target error:nil]) {
                failure = [XError errorWithCode:XErrorRestoreFailed];
            }
        }
        [XAccess releaseHandle:handle];
        dispatch_async(dispatch_get_main_queue(), ^{
            if (!failure) {
                [self markApplied:functionId applied:NO];
            }
            completion(failure);
        });
    });
}

@end
