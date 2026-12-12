#import "XError.h"

NSString *XErrorCodeString(XErrorCode code) {
    switch (code) {
        case XErrorInvalidKey:             return @"INVALID_KEY";
        case XErrorKeyExpired:             return @"KEY_EXPIRED";
        case XErrorDeviceLimit:            return @"DEVICE_LIMIT";
        case XErrorGameNotFound:           return @"GAME_NOT_FOUND";
        case XErrorFunctionNotFound:       return @"FUNCTION_NOT_FOUND";
        case XErrorFunctionInactive:       return @"FUNCTION_INACTIVE";
        case XErrorUpToDate:               return @"UP_TO_DATE";
        case XErrorNetwork:                return @"NETWORK";
        case XErrorChecksumMismatch:       return @"CHECKSUM_MISMATCH";
        case XErrorFileNotFoundInContainer:return @"FILE_NOT_FOUND_IN_CONTAINER";
        case XErrorBackupFailed:           return @"BACKUP_FAILED";
        case XErrorReplaceFailed:          return @"REPLACE_FAILED";
        case XErrorRestoreFailed:          return @"RESTORE_FAILED";
        case XErrorIncompatibleIOS:        return @"INCOMPATIBLE_IOS";
        case XErrorExploitFailed:          return @"EXPLOIT_FAILED";
        case XErrorAccessGrantFailed:      return @"ACCESS_GRANT_FAILED";
        case XErrorAppGroupMissing:        return @"APP_GROUP_MISSING";
        case XErrorPermissionDenied:       return @"PERMISSION_DENIED";
    }
    return @"UNKNOWN";
}

@implementation XError

+ (instancetype)errorWithCode:(XErrorCode)code {
    NSString *message = NSLocalizedString([@"error." stringByAppendingString:XErrorCodeString(code)], nil);
    return [self errorWithDomain:@"com.ruanwq.externalios"
                           code:code
                       userInfo:@{ NSLocalizedDescriptionKey : message }];
}

@end
