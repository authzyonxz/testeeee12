#import <Foundation/Foundation.h>

/// Códigos de erro (SPEC v1.1 §6). Cada código tem uma chave de localização
/// "error.<CODE>" nos Localizable.strings (pt-BR/en/es).
typedef NS_ENUM(NSInteger, XErrorCode) {
    XErrorInvalidKey = 1,
    XErrorKeyExpired,
    XErrorDeviceLimit,
    XErrorGameNotFound,
    XErrorFunctionNotFound,
    XErrorFunctionInactive,
    XErrorUpToDate,
    XErrorNetwork,
    XErrorChecksumMismatch,
    XErrorFileNotFoundInContainer,
    XErrorBackupFailed,
    XErrorReplaceFailed,
    XErrorRestoreFailed,
    XErrorIncompatibleIOS,
    XErrorExploitFailed,
    XErrorAccessGrantFailed,
    XErrorAppGroupMissing,
    XErrorPermissionDenied,
};

FOUNDATION_EXPORT NSString *XErrorCodeString(XErrorCode code);

@interface XError : NSError
+ (instancetype)errorWithCode:(XErrorCode)code;
@end
